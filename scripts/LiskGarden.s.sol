// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "forge-std/Script.sol";
import "../contracts/LiskGarden.sol";

contract LiskGardenScript is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerPrivateKey);
        LiskGarden garden = new LiskGarden();

        vm.stopBroadcast();

        console.log("LiskGarden deployed at:", address(garden));
    }
}
