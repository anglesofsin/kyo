set(CMAKE_AUTOMOC OFF)
set(CMAKE_AUTORCC OFF)
set(CMAKE_AUTOUIC OFF)

set(SOURCES)
compile_ipc(HubClient.ipc HubClientEndpoint.h)
compile_ipc(HubServer.ipc HubServerEndpoint.h)

# The messages between the Hub and the UI, which both of them need.
add_library(hubipc STATIC ${SOURCES})
target_include_directories(hubipc PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/../..)
target_include_directories(hubipc PRIVATE ${LADYBIRD_SOURCE_DIR}/Services/)
target_link_libraries(hubipc PRIVATE LibCore LibGfx LibHTTP LibIPC LibURL LibWebView)

set(SOURCES
    Application.cpp
    ConnectionFromUI.cpp
    Proxies.cpp
    View.cpp
)

add_library(hubservice STATIC ${SOURCES})
add_dependencies(hubservice hubipc)

target_include_directories(hubservice PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/../..)
target_include_directories(hubservice PRIVATE ${LADYBIRD_SOURCE_DIR}/Services/)

target_link_libraries(hubservice PRIVATE LibCore LibGfx LibHTTP LibIPC LibRequests LibURL LibWebView hubipc)

add_executable(Hub main.cpp)
target_include_directories(Hub PRIVATE ${LADYBIRD_SOURCE_DIR}/Services/)
target_link_libraries(Hub PRIVATE hubservice hubipc LibCore LibHTTP LibIPC LibMain LibRequests LibThreading LibURL LibWebView)

set_target_properties(Hub PROPERTIES OUTPUT_NAME ladybird-hub)
ladybird_sign_helper_process(Hub)

# Bundle fixed reader code in the Hub. The UI only supplies validated appearance
# options; it cannot submit arbitrary JavaScript through this operation.
set(KYO_READER_DIRECTORY "${LADYBIRD_SOURCE_DIR}/Shell/native/reader")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
    "${KYO_READER_DIRECTORY}/Readability.js" "${KYO_READER_DIRECTORY}/reader.js")
file(READ "${KYO_READER_DIRECTORY}/Readability.js" KYO_READABILITY_SOURCE)
file(READ "${KYO_READER_DIRECTORY}/reader.js" KYO_READER_CONTROLLER)
foreach(KYO_READER_PART KYO_READABILITY_SOURCE KYO_READER_CONTROLLER)
    string(FIND "${${KYO_READER_PART}}" ")KYO_READER\"" KYO_READER_DELIMITER_POSITION)
    if(NOT KYO_READER_DELIMITER_POSITION EQUAL -1)
        message(FATAL_ERROR "Reader source conflicts with the embedded string delimiter")
    endif()
endforeach()
configure_file(KyoReaderScript.h.in KyoReaderScript.h @ONLY)
