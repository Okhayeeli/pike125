// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

import {BaseTargetFunctions} from "@chimera/BaseTargetFunctions.sol";
import {BeforeAfter} from "../BeforeAfter.sol";
import {Properties} from "../Properties.sol";
// Chimera deps
import {vm} from "@chimera/Hevm.sol";

// Helpers
import {Panic} from "@recon/Panic.sol";

import "src/pike-market/modules/riskEngine/RiskEngineModule.sol";

abstract contract RiskEngineModuleTargets is
    BaseTargetFunctions,
    Properties
{
    /// CUSTOM TARGET FUNCTIONS - Add your own target functions here ///


    /// AUTO GENERATED TARGET FUNCTIONS - WARNING: DO NOT DELETE OR MODIFY THIS LINE ///

    function riskEngineModule_borrowAllowed(address pToken, address borrower, uint256 borrowAmount) public asActor {
        riskEngineModule.borrowAllowed(pToken, borrower, borrowAmount);
    }

    function riskEngineModule_configureEMode(uint8 categoryId, IRiskEngine.BaseConfiguration memory baseConfig) public asActor {
        riskEngineModule.configureEMode(categoryId, baseConfig);
    }

    function riskEngineModule_configureMarket(IPToken pToken, IRiskEngine.BaseConfiguration memory baseConfig) public asActor {
        riskEngineModule.configureMarket(pToken, baseConfig);
    }

    function riskEngineModule_enterMarkets(address[] memory pTokens) public asActor {
        riskEngineModule.enterMarkets(pTokens);
    }

    function riskEngineModule_exitMarket(address pTokenAddress) public asActor {
        riskEngineModule.exitMarket(pTokenAddress);
    }

    function riskEngineModule_mintVerify(address account) public asActor {
        riskEngineModule.mintVerify(account);
    }

    // function riskEngineModule_repayBorrowVerify(IPToken pToken, address account) public asActor {
    //     riskEngineModule.repayBorrowVerify(pToken, account);
    // }

    function riskEngineModule_setBorrowPaused(IPToken pToken, bool state) public asActor {
        riskEngineModule.setBorrowPaused(pToken, state);
    }

    function riskEngineModule_setCloseFactor(address pTokenAddress, uint256 newCloseFactorMantissa) public asActor {
        riskEngineModule.setCloseFactor(pTokenAddress, newCloseFactorMantissa);
    }

    function riskEngineModule_setMarketBorrowCaps(IPToken[] memory pTokens, uint256[] memory newBorrowCaps) public asActor {
        riskEngineModule.setMarketBorrowCaps(pTokens, newBorrowCaps);
    }

    function riskEngineModule_setMarketSupplyCaps(IPToken[] memory pTokens, uint256[] memory newSupplyCaps) public asActor {
        riskEngineModule.setMarketSupplyCaps(pTokens, newSupplyCaps);
    }

    function riskEngineModule_setMintPaused(IPToken pToken, bool state) public asActor {
        riskEngineModule.setMintPaused(pToken, state);
    }

    function riskEngineModule_setOracle(address newOracle) public asActor {
        riskEngineModule.setOracle(newOracle);
    }

    function riskEngineModule_setReserveShares(uint256 newOwnerShareMantissa, uint256 newConfiguratorShareMantissa) public asActor {
        riskEngineModule.setReserveShares(newOwnerShareMantissa, newConfiguratorShareMantissa);
    }

    function riskEngineModule_setSeizePaused(bool state) public asActor {
        riskEngineModule.setSeizePaused(state);
    }

    function riskEngineModule_setTransferPaused(bool state) public asActor {
        riskEngineModule.setTransferPaused(state);
    }

    function riskEngineModule_supportEMode(uint8 categoryId, bool isAllowed, address[] memory pTokens, bool[] memory collateralPermissions, bool[] memory borrowPermissions) public asActor {
        riskEngineModule.supportEMode(categoryId, isAllowed, pTokens, collateralPermissions, borrowPermissions);
    }

    function riskEngineModule_supportMarket(IPToken pToken) public asActor {
        riskEngineModule.supportMarket(pToken);
    }

    function riskEngineModule_switchEMode(uint8 newCategoryId) public asActor {
        riskEngineModule.switchEMode(newCategoryId);
    }

    function riskEngineModule_updateDelegate(address delegate, bool approved) public asActor {
        riskEngineModule.updateDelegate(delegate, approved);
    }
}