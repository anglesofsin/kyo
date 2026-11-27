// SPDX-License-Identifier: BSD-2-Clause
#pragma once
class ShellBackend;
namespace Ladybird {

class BrowserWindow;
void connectEngineSettings(ShellBackend&, BrowserWindow&);
void connectDownloads(ShellBackend&, BrowserWindow&);

}
