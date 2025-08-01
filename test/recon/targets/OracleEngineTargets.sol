// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

import {BaseTargetFunctions} from "@chimera/BaseTargetFunctions.sol";
import {BeforeAfter} from "../BeforeAfter.sol";
import {Properties} from "../Properties.sol";
// Chimera deps
import {vm} from "@chimera/Hevm.sol";

// Helpers
import {Panic} from "@recon/Panic.sol";

import "src/oracles/OracleEngine.sol";

abstract contract OracleEngineTargets is
    BaseTargetFunctions,
    Properties
{
    /// CUSTOM TARGET FUNCTIONS - Add your own target functions here ///


    /// AUTO GENERATED TARGET FUNCTIONS - WARNING: DO NOT DELETE OR MODIFY THIS LINE ///

    function oracleEngine_grantRole(bytes32 role, address account) public asActor {
        oracleEngine.grantRole(role, account);
    }

    function oracleEngine_initialize(address owner, address configurator) public asActor {
        oracleEngine.initialize(owner, configurator);
    }

    function oracleEngine_renounceRole(bytes32 role, address callerConfirmation) public asActor {
        oracleEngine.renounceRole(role, callerConfirmation);
    }

    function oracleEngine_revokeRole(bytes32 role, address account) public asActor {
        oracleEngine.revokeRole(role, account);
    }

    function oracleEngine_setAssetConfig(address asset, address mainOracle, address fallbackOracle, uint256 lowerBoundRatio, uint256 upperBoundRatio) public asActor {
        oracleEngine.setAssetConfig(asset, mainOracle, fallbackOracle, lowerBoundRatio, upperBoundRatio);
    }
}