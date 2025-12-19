// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {cRepute} from "../src/cRepute.sol";

/**
 * @title DeploycRepute
 * @notice Deployment script for cRepute contract on Celo network
 * @dev Run with: forge script script/DeploycRepute.s.sol --rpc-url <CELO_RPC_URL> --private-key <PRIVATE_KEY> --broadcast
 */
contract DeploycRepute is Script {
    function run() external returns (cRepute) {
        vm.startBroadcast();
        cRepute crepute = new cRepute();
        vm.stopBroadcast();

        // Log the deployed address
        console.log("cRepute deployed at:", address(crepute));

        return crepute;
    }
}