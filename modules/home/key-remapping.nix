let
  hidCapsLock = 30064771129;
  hidF18 = 30064771181;
  hidutilKeyMapping = builtins.toJSON {
    UserKeyMapping = [
      {
        HIDKeyboardModifierMappingSrc = hidCapsLock;
        HIDKeyboardModifierMappingDst = hidF18;
      }
    ];
  };
in
{
  launchd.agents.key-remapping = {
    enable = true;
    config = {
      Label = "com.local.KeyRemapping";
      ProgramArguments = [
        "/usr/bin/hidutil"
        "property"
        "--set"
        hidutilKeyMapping
      ];
      RunAtLoad = true;
    };
  };
}
