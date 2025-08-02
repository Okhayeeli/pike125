// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

import {Asserts} from "@chimera/Asserts.sol";
import {BeforeAfter} from "./BeforeAfter.sol";
import {MockERC20} from "@recon/MockERC20.sol";
import {vm} from "@chimera/Hevm.sol";
import {IPToken} from "@interfaces/IPToken.sol";
import "src/oracles/interfaces/IOracleEngine.sol";
import {IRiskEngine} from "@interfaces/IRiskEngine.sol";

abstract contract Properties is BeforeAfter, Asserts {
    // function prop_shares_change_with_underlying() public {
    //     if (
    //         _before.underlying_balance_of_ptoken_module
    //             == _after.underlying_balance_of_ptoken_module
    //     ) {
    //         eq(
    //             _before.total_supply_shares_of_ptoken_module,
    //             _after.total_supply_shares_of_ptoken_module,
    //             "Shares should not change if underlying balance does not change"
    //         );
    //     }
    // }

    function prop_shares_backed_by_underlying() public {
        if (pTokenModule.totalSupply() > 0) {
            gt(
                MockERC20(underlyingAsset).balanceOf(address(pTokenModule))
                    + pTokenModule.totalBorrows(),
                0,
                "Shares should be backed by underlying or borrows"
            );
        }
    }

    function prop_mint_increase_shares() public {
        if (currentOp == OpType.MINT) {
            gt(
                _after.total_supply_shares_of_ptoken_module,
                _before.total_supply_shares_of_ptoken_module,
                "Shares should increase after mint"
            );
        }
    }

    function prop_mint_increase_underlying() public {
        if (currentOp == OpType.MINT) {
            gt(
                _after.underlying_balance_of_ptoken_module,
                _before.underlying_balance_of_ptoken_module,
                "Underlying balance should increase after mint"
            );
        }
    }

    function prop_deposit_increase_shares() public {
        if (currentOp == OpType.DEPOSIT) {
            gt(
                _after.total_supply_shares_of_ptoken_module,
                _before.total_supply_shares_of_ptoken_module,
                "Shares should increase after deposit"
            );
        }
    }

    function prop_deposit_increase_underlying() public {
        if (currentOp == OpType.DEPOSIT) {
            gt(
                _after.underlying_balance_of_ptoken_module,
                _before.underlying_balance_of_ptoken_module,
                "Underlying balance should increase after deposit"
            );
        }
    }

    // function prop_account_due_for_liquidation() public {
    //     for (uint256 i = 0; i < _getActors().length; i++) {
    //         address actor = _getActors()[i];
    //         (,, uint256 accShortfall) = riskEngineModule.getAccountLiquidity(actor);
    //         if (accShortfall > 0) {
    //             uint256 borrowBalance = pTokenModule.borrowBalanceStored(actor);
    //             uint256 closeFactor = riskEngineModule.closeFactor(address(pTokenModule)); // Assume global or per-market access
    //             uint256 maxClose = (closeFactor * borrowBalance) / 1e18;
    //             uint256 repayAmount = maxClose > 0 ? maxClose : borrowBalance; // Fallback to borrowBalance if maxClose is 0
    //             if (repayAmount > 0) {
    //                 vm.prank(LIQUIDATOR);
    //                 uint256 res;
    //                 (bool success,) = address(pTokenModule).call(
    //                     abi.encodeWithSelector(
    //                         pTokenModule.liquidateBorrow.selector,
    //                         actor,
    //                         repayAmount,
    //                         IPToken(pTokenModule)
    //                     )
    //                 );
    //                 if (success) {
    //                     res = 1;
    //                 }
    //                 eq(
    //                     res,
    //                     1,
    //                     "Liquidation should succeed if account is due for liquidation and repayAmount > 0"
    //                 );
    //             }
    //         }
    //     }
    // }

    // function prop_account_due_for_liquidation() public {
    //     for (uint256 i = 0; i < _getActors().length; i++) {
    //         address actor = _getActors()[i];
    //         (,, uint256 accShortfall) = riskEngineModule.getAccountLiquidity(actor);
    //         if (accShortfall > 0) {
    //             vm.prank(LIQUIDATOR);

    //             uint256 res;

    //             (bool success,) = address(pTokenModule).call(
    //                 abi.encodeWithSelector(
    //                     pTokenModule.liquidateBorrow.selector,
    //                     actor,
    //                     accShortfall,
    //                     IPToken(pTokenModule)
    //                 )
    //             );

    //             if (success) {
    //                 res = 1;
    //             }

    //             eq(res, 1, "Liquidation should succeed if account is due for liquidation");
    //         }
    //     }
    // }

    function prop_self_transfer_always_fail() public {
        for (uint256 i = 0; i < _getActors().length; i++) {
            address _cActor = _getActors()[i];

            if (pTokenModule.balanceOf(_cActor) > 0) {
                uint256 sharesBefore = pTokenModule.balanceOf(_cActor);
                uint256 sharesToTransfer = between(1, sharesBefore / 8, sharesBefore / 2);
                vm.prank(_cActor);

                uint256 resNumber;

                (bool success,) = address(pTokenModule).call(
                    abi.encodeWithSelector(
                        pTokenModule.transfer.selector, _cActor, sharesToTransfer
                    )
                );

                if (success) {
                    resNumber = 1;
                }

                eq(resNumber, 0, "Self-transfer should always fail");
            }
        }
    }

    // function prop_transfer_works() public {
    //     for (uint256 i = 0; i < _getActors().length; i++) {
    //         address _cActor = _getActors()[i];

    //         if (pTokenModule.balanceOf(_cActor) > 0) {
    //             uint256 sharesBefore = pTokenModule.balanceOf(_cActor);
    //             uint256 sharesToTransfer = between(1, sharesBefore / 8, sharesBefore / 2);
    //             address recipient = address(10_203_040);

    //             vm.prank(_cActor);
    //             uint256 resNumber;
    //             (bool success,) = address(pTokenModule).call(
    //                 abi.encodeWithSelector(
    //                     pTokenModule.transfer.selector, recipient, sharesToTransfer
    //                 )
    //             );
    //             if (success) {
    //                 resNumber = 1;
    //             }
    //             eq(
    //                 resNumber,
    //                 1,
    //                 "Transfer should succeed if shares are available and recipient is valid"
    //             );

    //             eq(
    //                 pTokenModule.balanceOf(_cActor),
    //                 sharesBefore - sharesToTransfer,
    //                 "Sender's balance should decrease by transferred shares"
    //             );

    //             eq(
    //                 pTokenModule.balanceOf(recipient),
    //                 sharesToTransfer,
    //                 "Recipient's balance should increase by transferred shares"
    //             );
    //         }
    //     }
    // }

    function prop_account_liquidation_reduce_shortfall() public {
        for (uint256 i = 0; i < _getActors().length; i++) {
            address actor = _getActors()[i];
            (,, uint256 accShortfall) = riskEngineModule.getAccountLiquidity(actor);
            if (accShortfall > 0) {
                uint256 borrowBalance = pTokenModule.borrowBalanceStored(actor);
                uint256 closeFactor = riskEngineModule.closeFactor(address(pTokenModule)); // Assume global or per-market access
                uint256 maxClose = (closeFactor * borrowBalance) / 1e18;
                uint256 repayAmount = maxClose > 0 ? maxClose : borrowBalance; // Fallback to borrowBalance if maxClose is 0
                if (repayAmount > 0) {
                    vm.prank(LIQUIDATOR);

                    (bool success,) = address(pTokenModule).call(
                        abi.encodeWithSelector(
                            pTokenModule.liquidateBorrow.selector,
                            actor,
                            repayAmount,
                            IPToken(pTokenModule)
                        )
                    );
                    if (success) {
                        (,, uint256 newAccShortfall) =
                            riskEngineModule.getAccountLiquidity(actor);
                        gt(
                            accShortfall,
                            newAccShortfall,
                            "Liquidation should reduce account's shortfall"
                        );
                    }
                }
            }
        }
    }

    function prop_deposit_does_not_return_zero_shares() public {
        // for (uint256 i = 0; i < _getActors().length; i++) {
        // address actor = _getActors()[i];
        address actor = _getActor();
        uint256 sharesBefore = pTokenModule.balanceOf(actor);
        uint256 underlyingAmountToDeposit =
            between(1, 1, MockERC20(underlyingAsset).balanceOf(actor));

        vm.prank(actor);
        uint256 sharesReceived = pTokenModule.deposit(underlyingAmountToDeposit, actor);
        gt(
            sharesReceived,
            0,
            "Deposit should return non-zero shares if underlying amount is valid"
        );
        eq(
            pTokenModule.balanceOf(actor),
            sharesBefore + sharesReceived,
            "Actor's shares should increase by the amount received from deposit"
        );
        // }
    }

    // function prop_deposit_preview() public {
    //     address actor = _getActor();
    //     uint256 sharesBefore = pTokenModule.balanceOf(actor);

    //     if (MockERC20(underlyingAsset).balanceOf(actor) == 0) {
    //         MockERC20(underlyingAsset).mint(actor, type(uint128).max);
    //     }

    //     uint256 underlyingAmountToDeposit =
    //         between(1, 1, MockERC20(underlyingAsset).balanceOf(actor));

    //     uint256 previewedShares = pTokenModule.previewDeposit(underlyingAmountToDeposit);

    //     vm.prank(actor);
    //     uint256 sharesReceived = pTokenModule.deposit(underlyingAmountToDeposit, actor);

    //     gte(
    //         sharesReceived,
    //         previewedShares,
    //         "Deposit should mint greater than or equal to previewed shares"
    //     );

    //     gte(
    //         pTokenModule.balanceOf(actor),
    //         sharesBefore + previewedShares,
    //         "Actor's shares should be greater than or equal to the amount received from deposit"
    //     );
    // }

    /**
     *
     * totalSupply() when called with previewRedeem should return total redeemable underlying (borrows + underlying balanceof)
     *
     */
    function prop_total_supply_underlying() public {
        uint256 totalSupply = pTokenModule.totalSupply();
        uint256 totalBorrows = pTokenModule.totalBorrows();
        uint256 underlyingBalance =
            MockERC20(underlyingAsset).balanceOf(address(pTokenModule));

        uint256 totalRedeemable = pTokenModule.previewRedeem(totalSupply);

        gte(
            totalBorrows + underlyingBalance,
            totalRedeemable,
            "Total redeemable should be less than or equal to total borrows + underlying balance"
        );
    }

    function prop_shares_roundtrip() public {
        address actor = _getActor();
        uint256 sharesBefore = pTokenModule.balanceOf(actor);

        if (MockERC20(underlyingAsset).balanceOf(actor) == 0) {
            MockERC20(underlyingAsset).mint(actor, type(uint128).max);
        }

        uint256 oldUnderlyingBalance = MockERC20(underlyingAsset).balanceOf(actor);

        uint256 underlyingAmountToDeposit =
            between(1, 1, MockERC20(underlyingAsset).balanceOf(actor));

        vm.prank(actor);
        uint256 sharesReceived = pTokenModule.deposit(underlyingAmountToDeposit, actor);

        // uint256 sharesAfterDeposit = pTokenModule.balanceOf(actor);

        vm.prank(actor);
        // uint256 underlyingRedeemed = pTokenModule.redeem(sharesReceived, actor, actor);
        pTokenModule.redeem(sharesReceived, actor, actor);

        lte(
            MockERC20(underlyingAsset).balanceOf(actor),
            oldUnderlyingBalance,
            "Underlying balance after redeem should equal "
        );

        eq(
            pTokenModule.balanceOf(actor),
            sharesBefore,
            "Shares after redeem should return to original amount"
        );
    }

    // function prop_repay_borrow_reduce_borrow_balance() public {
    //     address actor = _getActor();
    //     uint256 borrowBalanceBefore = pTokenModule.borrowBalanceStored(actor);

    //     if (MockERC20(underlyingAsset).balanceOf(actor) < borrowBalanceBefore) {
    //         MockERC20(underlyingAsset).mint(actor, borrowBalanceBefore);
    //     }

    //     if (borrowBalanceBefore > 0) {
    //         uint256 repayAmount = between(1, 1, borrowBalanceBefore);

    //         vm.prank(actor);
    //         uint256 resNumber;

    //         (bool success,) = address(pTokenModule).call(
    //             abi.encodeWithSelector(
    //                 pTokenModule.repayBorrow.selector, repayAmount, actor
    //             )
    //         );

    //         if (success) {
    //             resNumber = 1;
    //         }

    //         eq(
    //             resNumber,
    //             1,
    //             "Repay should succeed if borrow balance is greater than zero"
    //         );

    //         lt(
    //             pTokenModule.borrowBalanceStored(actor),
    //             borrowBalanceBefore,
    //             "Borrow balance should decrease after repayment"
    //         );
    //     }
    // }

    function prop_totalCash_totalBorrows_totalReserves_totalSupply_ratio() public {
        if (pTokenModule.totalSupply() > 0) {
            gt(
                pTokenModule.getCash() + pTokenModule.totalBorrows()
                    + pTokenModule.totalReserves(),
                pTokenModule.totalSupply(),
                "Total cash + total borrows + total reserves should be greater than total supply"
            );
        }
    }

    function prop_totalCash_totalBorrows_totalReserves_ratio() public {
        if (pTokenModule.totalReserves() > 0) {
            gt(
                pTokenModule.getCash() + pTokenModule.totalBorrows(),
                pTokenModule.totalReserves(),
                "Total cash + total borrows should be greater than total reserves"
            );
        }
    }

    function prop_borrow_should_not_reduce_shares(uint256 borrowAmount) public {
        address _cActor = _getActor();

        if (MockERC20(underlyingAsset).balanceOf(_cActor) == 0) {
            MockERC20(underlyingAsset).mint(_cActor, type(uint128).max);
        }

        uint256 oraclePrice = IOracleEngine(
            IRiskEngine(address(riskEngineModule)).oracle()
        ).getUnderlyingPrice(IPToken(address(pTokenModule)));
        uint256 collateralFactor = 745_000_000_000_000_000; // 7.45e17 from trace
        uint256 exchangeRate = pTokenModule.exchangeRateStored(); // e.g., 2e14
        uint256 tokensToDenom = (oraclePrice * collateralFactor * exchangeRate) / 1e36;
        // Deposit enough to cover borrowAmount as shortfall
        uint256 depositAmount = (borrowAmount + tokensToDenom - 1) / tokensToDenom;

        // Bound to actor’s balance
        depositAmount =
            between(depositAmount, 1, MockERC20(underlyingAsset).balanceOf(_cActor));
        pTokenModule.deposit(depositAmount, _cActor);

        borrowAmount = between(borrowAmount, 0, pTokenModule.getCash());
        (,, uint256 shortfall) = IRiskEngine(address(riskEngineModule))
            .getHypotheticalAccountLiquidity(_cActor, address(pTokenModule), 0, borrowAmount);
        require(shortfall == 0);

        uint256 sharesBefore = pTokenModule.balanceOf(_cActor);
        uint256 prevTotalSupply = pTokenModule.totalSupply();

        pTokenModule.borrow(borrowAmount);

        eq(
            pTokenModule.balanceOf(_cActor),
            sharesBefore,
            "Shares of actor should not change after borrowing"
        );

        eq(
            pTokenModule.totalSupply(),
            prevTotalSupply,
            "Total supply of shares should not change after borrowing"
        );
    }
}
