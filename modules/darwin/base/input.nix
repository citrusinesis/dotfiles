{ lib, ... }:
let
  symbolicHotKeyIds = {
    selectPreviousInputSource = "60";
    selectNextInputSource = "61";
    showSpotlightSearch = "64";
    showFinderSearchWindow = "65";
    moveLeftASpace = "79";
    moveRightASpace = "81";
    showNotificationCenter = "163";
  };

  noAscii = 65535;
  noModifiers = 0;
  ctrlArrowModifiers = 8650752;

  f13KeyCode = 105;
  f18KeyCode = 79;
  leftArrowKeyCode = 123;
  rightArrowKeyCode = 124;

  standardShortcut = keyCode: modifiers: {
    enabled = lib.mkDefault true;
    value = {
      parameters = lib.mkDefault [
        noAscii
        keyCode
        modifiers
      ];
      type = lib.mkDefault "standard";
    };
  };

  disabledShortcut = {
    enabled = lib.mkDefault false;
  };
in
{
  system.defaults = {
    CustomUserPreferences = {
      "com.apple.HIToolbox" = {
        AppleEnabledInputSources = lib.mkDefault [
          {
            InputSourceKind = "Keyboard Layout";
            "KeyboardLayout ID" = 252;
            "KeyboardLayout Name" = "ABC";
          }
          {
            "Bundle ID" = "com.apple.inputmethod.Korean";
            "Input Mode" = "com.apple.inputmethod.Korean.2SetKorean";
            InputSourceKind = "Input Mode";
          }
          {
            "Bundle ID" = "com.apple.inputmethod.Korean";
            InputSourceKind = "Keyboard Input Method";
          }
          {
            "Bundle ID" = "com.apple.CharacterPaletteIM";
            InputSourceKind = "Non Keyboard Input Method";
          }
        ];
      };

      "com.apple.symbolichotkeys" = {
        AppleSymbolicHotKeys = {
          ${symbolicHotKeyIds.showNotificationCenter} = standardShortcut f13KeyCode noModifiers;
          ${symbolicHotKeyIds.selectPreviousInputSource} = disabledShortcut;
          ${symbolicHotKeyIds.selectNextInputSource} = standardShortcut f18KeyCode noModifiers;
          ${symbolicHotKeyIds.showSpotlightSearch} = disabledShortcut;
          ${symbolicHotKeyIds.showFinderSearchWindow} = disabledShortcut;
          ${symbolicHotKeyIds.moveLeftASpace} = standardShortcut leftArrowKeyCode ctrlArrowModifiers;
          ${symbolicHotKeyIds.moveRightASpace} = standardShortcut rightArrowKeyCode ctrlArrowModifiers;
        };
      };
    };

    hitoolbox = {
      AppleFnUsageType = lib.mkDefault "Show Emoji & Symbols";
    };

    trackpad = {
      Clicking = lib.mkDefault false;
      TrackpadFourFingerHorizSwipeGesture = lib.mkDefault 0;
      TrackpadFourFingerPinchGesture = lib.mkDefault 2;
      TrackpadFourFingerVertSwipeGesture = lib.mkDefault 0;
      TrackpadRightClick = lib.mkDefault true;
      TrackpadThreeFingerDrag = lib.mkDefault false;
      TrackpadThreeFingerHorizSwipeGesture = lib.mkDefault 2;
      TrackpadThreeFingerVertSwipeGesture = lib.mkDefault 2;
    };
  };
}
