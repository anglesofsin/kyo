// SPDX-License-Identifier: BSD-2-Clause
#include "ShellView.h"
#include <QFileInfo>
#include "ShellBackend.h"
#include "VaultBridge.h"
#include <QCoreApplication>
#include <QFontDatabase>
#include <QFont>
#include <QHash>
#include <QIcon>
#include <QKeyEvent>
#include <QKeySequence>
#include <QQuickWindow>
#include <QQuickItem>
#include <QLabel>
#include <QLibraryInfo>
#include <QMutex>
#include <QMutexLocker>
#include <QPainterPath>
#include <QPainter>
#include <QTimer>
#include <QRegion>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QQuickWidget>
#include <QResizeEvent>
#include <QWindow>
#include <cstdio>

// Only raster images already decoded by the engine enter this provider. QML
// never fetches a site's icon URL or interprets an untrusted SVG on its own.
class ShellIconProvider final : public QQuickImageProvider {
public:
    explicit ShellIconProvider(bool fullSize = false)
        : QQuickImageProvider(QQuickImageProvider::Image)
        , m_fullSize(fullSize)
    {
    }
    bool update(qulonglong id, QImage const& image)
    {
        QMutexLocker lock(&m_mutex);
        if (image.isNull())
            return m_images.remove(id) > 0;
        if (m_images.value(id) == image)
            return false;
        m_images.insert(id, image);
        return true;
    }
    QImage requestImage(QString const& key, QSize* size, QSize const& requested) override
    {
        bool valid = false;
        auto id = key.section('?', 0, 0).toULongLong(&valid);
        if (!valid)
            return {};
        QMutexLocker lock(&m_mutex);
        auto image = m_images.value(id);
        if (size)
            *size = image.size();
        if (!image.isNull() && requested.isValid())
            return image.scaled(m_fullSize ? requested : requested.boundedTo(QSize(128, 128)), Qt::KeepAspectRatio, Qt::SmoothTransformation);
        return image;
    }

private:
    bool m_fullSize { false };
    QMutex m_mutex;
    QHash<qulonglong, QImage> m_images;
};

// Explicitly initialize resources when linked into the Ladybird static library.
static void loadResources()
{
    Q_INIT_RESOURCE(kyo_shell);
    Q_INIT_RESOURCE(kyo_reader);
#ifdef KYO_QML_COMPILED_CACHE
    Q_INIT_RESOURCE(qmlcache_kyo_shell);
#endif
}
ShellView::ShellView(QString const& binary, QString const& session, bool privateMode, QWidget* parent)
    : QWidget(parent)
    , m_backend(new ShellBackend(binary, session, privateMode, this))
    , m_quick(new QQuickWidget(this))
{
    qApp->installEventFilter(this);
    loadResources();
    m_backdropProvider = new ShellIconProvider(true);
    m_quick->engine()->addImageProvider("panel-backdrop", m_backdropProvider);
    connect(m_backend, &ShellBackend::panelBackdropRequested, this, [this] {
        auto token = ++m_backdropToken;
        m_backdropPending = true;
        m_backdrop = m_quick->grabFramebuffer();
        m_backdrop.setDevicePixelRatio(1);
        if (m_backdrop.isNull()) {
            m_backdrop = QImage(size(), QImage::Format_ARGB32_Premultiplied);
            m_backdrop.fill(palette().color(QPalette::Window));
        }
        if (m_content && !m_content->isHidden()) {
            emit nativeBackdropRequested(token);
            QTimer::singleShot(250, this, [this, token] { completeBackdrop(token); });
        } else {
            completeBackdrop(token);
        }
    });
    m_icons = new ShellIconProvider;
    m_quick->engine()->addImageProvider("tab-icons", m_icons);
    if (!QStringLiteral(KYO_QT_SVG_PLUGIN_PATH).isEmpty())
        QCoreApplication::addLibraryPath(QStringLiteral(KYO_QT_SVG_PLUGIN_PATH));
    QFontDatabase::addApplicationFont(QStringLiteral(":" KYO_QML_RESOURCE_ROOT "/fonts/Inter.ttf"));
#ifdef Q_OS_MACOS
    auto chromeFont=QFontDatabase::systemFont(QFontDatabase::GeneralFont);
#else
    // Ardia Linux uses Arial (Liberation Sans via fontconfig); macOS uses its system face.
    QFont chromeFont("Arial");
#endif
    chromeFont.setPixelSize(13);
    chromeFont.setStyleHint(QFont::SansSerif);
    chromeFont.setLetterSpacing(QFont::AbsoluteSpacing,-0.15);
    QGuiApplication::setFont(chromeFont);
    setFont(chromeFont);
    m_quick->setFont(chromeFont);
    setMinimumSize(640, 440);
    connect(m_backend, &ShellBackend::moveWindowRequested, this, [this] { if(auto* handle=window()->windowHandle())handle->startSystemMove(); });
    connect(m_backend, &ShellBackend::resizeWindowRequested, this, [this](int edges) { if(auto* handle=window()->windowHandle())handle->startSystemResize(Qt::Edges(edges)); });
    m_quick->setResizeMode(QQuickWidget::SizeRootObjectToView);
    m_quick->engine()->addImportPath(KYO_QML_IMPORT_PATH);
    m_quick->engine()->addImportPath(QCoreApplication::applicationDirPath() + "/../qml");
    m_quick->engine()->addImportPath(QCoreApplication::applicationDirPath() + "/../Resources/qml");
    m_quick->rootContext()->setContextProperty("kyoFontFamily", chromeFont.family());
    m_quick->rootContext()->setContextProperty("backend", m_backend);
    m_quick->rootContext()->setContextProperty("vaultService", new VaultBridge(binary, session, privateMode, this));
    connect(m_quick, &QQuickWidget::statusChanged, this, [this](QQuickWidget::Status status) {
        if (status != QQuickWidget::Error)
            return;
        QStringList errors;
        for (auto const& error : m_quick->errors())
            errors << error.toString();
        m_backend->fail(errors.join('\n'));
        if (!m_failure) {
            m_failure = new QLabel(this);
            m_failure->setTextFormat(Qt::PlainText);
            m_failure->setWordWrap(true);
            m_failure->setAlignment(Qt::AlignCenter);
            m_failure->setMargin(30);
        }
        m_failure->setText(tr("Kyo could not load its interface.\n\n%1").arg(errors.join('\n')));
        m_failure->setGeometry(rect());
        m_failure->show();
        m_failure->raise();
    });
    connect(m_quick->engine(), &QQmlEngine::warnings, this, [](QList<QQmlError> const& errors) { for(auto const& error:errors) fprintf(stderr,"QML: %s\n",qPrintable(error.toString())); });
    auto source = qApp->property("kyoLiveQml").toBool()
        ? QUrl::fromLocalFile(QFileInfo(QStringLiteral(__FILE__)).absolutePath() + "/qml/Shell.qml")
        : QUrl(QStringLiteral("qrc:" KYO_QML_RESOURCE_ROOT "/Shell.qml"));
    m_quick->engine()->addImportPath(source.resolved(QUrl("../")).toString());
    m_quick->setSource(source);
    connect(m_backend, &ShellBackend::viewportChanged, this, [this](int x, int y, int width, int height, bool visible, int radius) {
        if (!m_content)
            return;
        auto geometry = QRect(x, y, width, height);
        if (m_content->geometry() != geometry)
            m_content->setGeometry(geometry);
        applyViewportMask(m_content, radius);
        if (m_content->isHidden() == visible)
            m_content->setVisible(visible);
        if (visible)
            m_content->raise();
        if (m_navigationCover && !m_navigationCover->isHidden()) {
            m_navigationCover->setGeometry(m_content->geometry());
            m_navigationCover->raise();
        }
    });
}
void ShellView::applyViewportMask(QWidget* widget, int radius)
{
    radius = qBound(0, radius, 24);
    if (widget->property("kyoMaskRadius").toInt() == radius && widget->property("kyoMaskSize").toSize() == widget->size())
        return;
    widget->setProperty("kyoMaskRadius", radius);
    widget->setProperty("kyoMaskSize", widget->size());
    if (!radius || widget->size().isEmpty()) {
        widget->clearMask();
        return;
    }
    QPainterPath path;
    path.addRoundedRect(QRectF(widget->rect()), radius, radius);
    widget->setMask(QRegion(path.toFillPolygon().toPolygon()));
}
void ShellView::isolateNativeContent(QWidget* content)
{
    // A Quick widget's RHI texture is composed by the top-level backing store.
    // Give the page container its own child surface so raster page widgets and
    // native GPU page windows do not depend on sibling Quick composition order.
    // AA_DontCreateNativeWidgetSiblings is set by the browser entry point.
    content->setAttribute(Qt::WA_DontCreateNativeAncestors);
    content->setAttribute(Qt::WA_NativeWindow);
}
void ShellView::setContent(QWidget* content)
{
    m_content = content;
    m_backend->setNativeContent();
    content->setParent(this);
    isolateNativeContent(content);
    content->hide();
    m_backend->replayViewport();
}
void ShellView::resizeEvent(QResizeEvent* event)
{
    QWidget::resizeEvent(event);
    m_quick->setGeometry(rect());
    if (m_failure)
        m_failure->setGeometry(rect());
}

ShellView::~ShellView()
{
    qApp->removeEventFilter(this);
    delete m_quick;
    m_quick = nullptr;
}

bool ShellView::eventFilter(QObject* watched, QEvent* event)
{
    // The full browser routes shortcuts through KyoAdapter. Embedded QQuickWidget
    // previews need a QWidget event route: their offscreen Quick window is not
    // the active native window used by Qt Quick's shortcut map.
    if (!m_backend->ready() || m_backend->nativeContent() || m_backend->shortcutRecording()
        || (event->type() != QEvent::KeyPress && event->type() != QEvent::ShortcutOverride))
        return QWidget::eventFilter(watched, event);
    auto* widget = qobject_cast<QWidget*>(watched);
    if (!(widget && (widget == this || (widget->window() == window() && isAncestorOf(widget)))) && watched != m_quick->quickWindow())
        return QWidget::eventFilter(watched, event);
    auto* root = m_quick->rootObject();
    if (!root) return false;
    auto* key = static_cast<QKeyEvent*>(event);
    if (key->key() == Qt::Key_Escape && (m_backend->chromeMenusOpen() || !root->property("panel").toString().isEmpty())) {
        event->accept();
        if (event->type() == QEvent::KeyPress) {
            if (m_backend->chromeMenusOpen())
                m_backend->dismissMenus();
            else
                root->setProperty("panel", "");
        }
        return true;
    }
    auto modifiers = key->modifiers() & (Qt::ControlModifier | Qt::ShiftModifier | Qt::AltModifier | Qt::MetaModifier);
    auto sequence = QKeySequence(key->key() | modifiers.toInt()).toString(QKeySequence::PortableText);
    for (auto const& value : m_backend->shortcutCatalog()) {
        auto shortcut = value.toMap();
        if (!shortcut.value("bindings").toStringList().contains(sequence)) continue;
        event->accept();
        if (event->type() == QEvent::KeyPress && !key->isAutoRepeat())
            QMetaObject::invokeMethod(root, "activateShortcut", Q_ARG(QVariant, shortcut.value("id")));
        return true;
    }
    return QWidget::eventFilter(watched, event);
}

void ShellView::setTabIcon(qulonglong id, QIcon const& icon)
{
    auto image = icon.isNull() ? QImage() : icon.pixmap(32, 32).toImage().convertToFormat(QImage::Format_ARGB32_Premultiplied);
    if (m_icons->update(id, image))
        m_backend->iconUpdated(id, !image.isNull());
}

void ShellView::composeBackdropPage(qulonglong token, QImage const& page, QRect const& geometry)
{
    if (token != m_backdropToken || !m_backdropPending || page.isNull())
        return;
    QPainter painter(&m_backdrop);
    painter.scale(m_backdrop.width() / qMax(1.0, static_cast<double>(width())), m_backdrop.height() / qMax(1.0, static_cast<double>(height())));
    painter.drawImage(geometry, page);
}
void ShellView::completeBackdrop(qulonglong token)
{
    if (token != m_backdropToken || !m_backdropPending)
        return;
    m_backdropPending = false;
    m_backdropProvider->update(1, m_backdrop);
    m_lastBackdrop = m_backdrop;
    m_backdrop = {};
    m_backend->panelBackdropCaptured();
}

void ShellView::coverNavigation(qulonglong id)
{
    if (!m_content || m_lastBackdrop.isNull())
        return;
    m_navigationId = id;
    if (!m_navigationCover) {
        m_navigationCover = new QLabel(this);
        isolateNativeContent(m_navigationCover);
        m_navigationCover->setScaledContents(true);
    }
    auto geometry = m_content->geometry();
    double scaleX = static_cast<double>(m_lastBackdrop.width()) / qMax(1, width());
    double scaleY = static_cast<double>(m_lastBackdrop.height()) / qMax(1, height());
    QRect source(qRound(geometry.x() * scaleX), qRound(geometry.y() * scaleY), qRound(geometry.width() * scaleX), qRound(geometry.height() * scaleY));
    m_navigationCover->setPixmap(QPixmap::fromImage(m_lastBackdrop.copy(source)));
    m_navigationCover->setGeometry(geometry);
    m_navigationCover->show();
    m_navigationCover->raise();
    QTimer::singleShot(10000, this, [this, id] { revealNavigation(id); });
}
void ShellView::revealNavigation(qulonglong id)
{
    if (id != m_navigationId || !m_navigationCover)
        return;
    m_navigationCover->hide();
    m_navigationCover->clear();
    m_navigationId = 0;
}
