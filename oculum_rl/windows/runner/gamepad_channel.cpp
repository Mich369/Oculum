#include "gamepad_channel.h"

#include <Xinput.h>
#include <flutter/standard_method_codec.h>

#include <cstdint>

namespace {

flutter::EncodableList ReadControllers(HWND owner) {
  flutter::EncodableList readings;
  const HWND foreground = GetForegroundWindow();
  if (foreground == nullptr || GetAncestor(foreground, GA_ROOT) != owner ||
      IsIconic(owner)) {
    return readings;
  }

  using flutter::EncodableList;
  using flutter::EncodableValue;
  for (DWORD index = 0; index < XUSER_MAX_COUNT; ++index) {
    XINPUT_STATE state{};
    if (XInputGetState(index, &state) != ERROR_SUCCESS) {
      continue;
    }
    const XINPUT_GAMEPAD& pad = state.Gamepad;
    // Keep hardware indices intact even when another controller disconnects.
    readings.emplace_back(EncodableList{
        EncodableValue(static_cast<int32_t>(index)),
        EncodableValue(static_cast<int64_t>(state.dwPacketNumber)),
        EncodableValue(static_cast<int32_t>(pad.wButtons)),
        EncodableValue(static_cast<int32_t>(pad.bLeftTrigger)),
        EncodableValue(static_cast<int32_t>(pad.bRightTrigger)),
        EncodableValue(static_cast<int32_t>(pad.sThumbLX)),
        EncodableValue(static_cast<int32_t>(pad.sThumbLY)),
        EncodableValue(static_cast<int32_t>(pad.sThumbRX)),
        EncodableValue(static_cast<int32_t>(pad.sThumbRY)),
    });
  }
  return readings;
}

}  // namespace

std::unique_ptr<GamepadChannel> CreateGamepadChannel(
    flutter::BinaryMessenger* messenger, HWND owner) {
  auto channel = std::make_unique<GamepadChannel>(
      messenger, "oculum_rl/gamepads",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [owner](const flutter::MethodCall<flutter::EncodableValue>& call,
              std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                  result) {
        if (call.method_name() != "read") {
          result->NotImplemented();
          return;
        }
        result->Success(flutter::EncodableValue(ReadControllers(owner)));
      });
  return channel;
}
