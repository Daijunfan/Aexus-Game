/*
 * Copyright (C) 2026 Zhou Qiankang <wszqkzqk@qq.com>
 *
 * SPDX-License-Identifier: LGPL-3.0-or-later
 *
 * This file is part of PvZ-Portable.
 *
 * PvZ-Portable is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * PvZ-Portable is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with PvZ-Portable. If not, see <https://www.gnu.org/licenses/>.
 */

#include "LawnApp.h"
#include "Resources.h"
#include "PvzpLib/PvzpStringFile.h"
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#ifdef PVZ_MACOS_EXTENSIONS
#include "HeadlessDriver.h"
#include "MacMenuBridge.h"
#endif
using namespace Sexy;

#ifdef __SWITCH__
#include <switch.h>
#endif

#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#endif

int main(int argc, char** argv)
{
#ifdef __SWITCH__
	consoleDebugInit(debugDevice_SVC);
#endif

#ifdef PVZ_MACOS_EXTENSIONS
	if (!pvz_macos::HeadlessDriver::ParseArgs(argc, argv))
		return 2;
	if (pvz_macos::HeadlessDriver::GetConfig().command == pvz_macos::CliCommand::Help)
	{
		pvz_macos::HeadlessDriver::PrintUsage(argc > 0 ? argv[0] : "plants-vs-zombies");
		return 0;
	}
	if (pvz_macos::HeadlessDriver::GetConfig().command == pvz_macos::CliCommand::ListStages)
	{
		return pvz_macos::HeadlessDriver::RunListStages();
	}
	if (pvz_macos::HeadlessDriver::IsHeadless())
	{
		pvz::macos::MacMenuBridge::EnterHeadlessActivationPolicy();
		pvz_macos::HeadlessDriver::PrepareEnvironment();
	}
#endif

	PvzpStringListSetColors(gLawnStringFormats, gLawnStringFormatCount);
	gExtractResourcesByName = Sexy::ExtractResourcesByName;
	gLawnApp = new LawnApp();
#ifdef PVZ_MACOS_EXTENSIONS
	gLawnApp->SetArgs(pvz_macos::HeadlessDriver::GetEngineArgc(), pvz_macos::HeadlessDriver::GetEngineArgv());
#else
	gLawnApp->SetArgs(argc, argv);
#endif
	gLawnApp->Init();

#ifdef PVZ_MACOS_EXTENSIONS
	if (pvz_macos::HeadlessDriver::ShouldInterceptMain())
	{
		int rc = pvz_macos::HeadlessDriver::Run(gLawnApp);
		gLawnApp->Shutdown();
		delete gLawnApp;
		gLawnApp = nullptr;
		pvz_macos::HeadlessDriver::Cleanup();
		SDL_Quit();
		return rc;
	}
#endif

	gLawnApp->Start();
#ifndef __EMSCRIPTEN__
	gLawnApp->Shutdown();
	delete gLawnApp;
	gLawnApp = nullptr;
#ifdef PVZ_MACOS_EXTENSIONS
	pvz_macos::HeadlessDriver::Cleanup();
#endif
	SDL_Quit();
#endif

	return 0;
};
