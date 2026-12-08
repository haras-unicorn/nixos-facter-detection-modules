{
  self,
  selfLib,
  lib,
  ...
}:

let
  reports =
    builtins.map
      (
        { name, ... }:
        let
          testName = lib.removeSuffix ".json" (lib.removePrefix "report-" name);
          reportPath = "${self}/test/report-${testName}.json";
          report = builtins.fromJSON (builtins.readFile reportPath);
          detectionPath = "${self}/test/detection-${testName}.json";
          detectionRead = lib.trim (builtins.readFile detectionPath);
          detection =
            if builtins.pathExists detectionPath && detectionRead != "" then
              builtins.fromJSON detectionRead
            else
              { };
        in
        {
          name = testName;
          version = builtins.toString report.version;
          inherit report;
          expected = detection;
        }
      )
      (
        builtins.filter ({ name, value }: value == "regular" && lib.hasPrefix "report" name) (
          lib.attrsToList (builtins.readDir "${self}/test")
        )
      );

  makeTest =
    {
      name,
      version,
      report,
      expected,
    }:
    let
      eval = lib.evalModules {
        modules = builtins.attrValues selfLib.nixosModules ++ [
          selfLib.modules.hardwareFacterReport
          {
            _file = ./detection.nix;
            key = ./detection.nix;

            hardware.facter = {
              inherit report;
            };
          }
        ];
      };

      expr = selfLib.filter.filterAttrsAndListsRecursive (
        name: _: name != "deviceSubmodule" && name != "device"
      ) eval.config.hardware.facter.detection;
    in
    {
      name = "test-${name}";
      value =
        if expected == { } then
          builtins.throw (
            "Expected detection for test '${name}' version '${version}' is empty."
            + " Please put the following in 'test/detection-${name}.json':"
            + " '${builtins.toJSON expr}'"
          )
        else
          {
            inherit expr expected;
          };
    };
in
{
  self.unitTests.detection = builtins.listToAttrs (builtins.map makeTest reports);
}
