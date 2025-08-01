// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

import {Setup} from "./Setup.sol";
import {MockERC20} from "@recon/MockERC20.sol";

// ghost variables for tracking state variable values before and after function calls
abstract contract BeforeAfter is Setup {
    enum OpType {
        GENERIC,
        DEPOSIT,
        MINT,
        WITHDRAW,
        REDEEM,
        BORROW,
        REPAY_BORROW,
        LIQUIDATE
    }

    OpType currentOp;

    struct Vars {
        uint256 underlying_balance_of_ptoken_module;
        uint256 total_supply_shares_of_ptoken_module;
    }

    Vars internal _before;
    Vars internal _after;

    modifier updateGhostsWithType(OpType op) {
        currentOp = op;
        __before();
        _;
        __after();
    }

    modifier updateGhosts() {
        __before();
        _;
        __after();
    }

    function __before() internal {
        _before.underlying_balance_of_ptoken_module =
            MockERC20(underlyingAsset).balanceOf(address(pTokenModule));
        _before.total_supply_shares_of_ptoken_module = pTokenModule.totalSupply();
    }

    function __after() internal {
        _after.underlying_balance_of_ptoken_module =
            MockERC20(underlyingAsset).balanceOf(address(pTokenModule));
        _after.total_supply_shares_of_ptoken_module = pTokenModule.totalSupply();
    }
}
