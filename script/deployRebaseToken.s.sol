// SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import {Script} from "forge-std/Script.sol";
import {rebaseToken} from "src/rebaseToken.sol";

contract deployRebaseToken is Script {
    rebaseToken rsb;

    function run() public {
        vm.startBroadcast();
        rsb = new rebaseToken();
        vm.stopBroadcast();
    }
}
