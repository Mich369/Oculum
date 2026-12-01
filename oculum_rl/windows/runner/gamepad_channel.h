#ifndef RUNNER_GAMEPAD_CHANNEL_H_
#define RUNNER_GAMEPAD_CHANNEL_H_

#include <windows.h>

#include <flutter/method_channel.h>

#include <memory>

using GamepadChannel = flutter::MethodChannel<flutter::EncodableValue>;

std::unique_ptr<GamepadChannel> CreateGamepadChannel(
    flutter::BinaryMessenger* messenger, HWND owner);

#endif  // RUNNER_GAMEPAD_CHANNEL_H_
