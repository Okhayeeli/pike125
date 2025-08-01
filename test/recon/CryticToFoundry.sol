// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

import {FoundryAsserts} from "@chimera/FoundryAsserts.sol";

import "forge-std/console2.sol";

import {Test} from "forge-std/Test.sol";
import {TargetFunctions} from "./TargetFunctions.sol";
import {IPToken} from "@interfaces/IPToken.sol";

// forge test --match-contract CryticToFoundry -vv
contract CryticToFoundry is Test, TargetFunctions, FoundryAsserts {
    function setUp() public {
        setup();
    }

    // forge test --match-test test_crytic -vvv
    function test_crytic() public {
        // TODO: add failing property tests here for debugging
    }

    // // forge test --match-test test_prop_account_due_for_liquidation_ngpo -vvv

    // function test_prop_account_due_for_liquidation_ngpo() public {

    //    vm.roll(111728);
    //    vm.warp(1160508);
    //    pTokenModule_redeem_clamped(10724911518803930506136526097148341104979359689433182112299636798624700682504, 0x000000000000000000000000000000000000dEaD, 0xA5668d1a670C8e192B4ef3F2d47232bAf287E2cF);

    //    vm.roll(111728);
    //    vm.warp(1160508);
    //    pTokenModule_borrow_clamped(3337185560308444895486354324773409671444083809338587207178841862690163999249);

    //    vm.roll(111728);
    //    vm.warp(1160508);
    //    pTokenModule_redeem_clamped(1888995366433934681502271656126984132047684659070830548134439626751989700364, 0x84404988DdE98009C1bAf3E3E4982B89cb46b67e, 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266);

    //    vm.roll(111728);
    //    vm.warp(1160508);
    //    prop_account_due_for_liquidation();
    // }

    // // forge test --match-test test_prop_deposit_preview_cahe -vvv

    // function test_prop_deposit_preview_cahe() public {

    //    vm.roll(30);
    //    vm.warp(30);
    //    prop_deposit_preview();
    // }

    // // forge test --match-test test_prop_deposit_preview_81bc -vvv

    // function test_prop_deposit_preview_81bc() public {

    //    vm.roll(592);
    //    vm.warp(71150);
    //    prop_deposit_preview();
    // }

    // forge test --match-test test_pTokenModule_repayBorrow_clamped_2nll -vvv
    function test_pTokenModule_repayBorrow_clamped_2nll() public {
    
        pTokenModule_borrow_clamped(10730188442365486776222178948845479225689274);
    
        riskEngineModule_exitMarket(0x094bdf1fc7ed373608f751E6941ccAf67991A663);
    
        pTokenModule_borrow_clamped(1);
    
        pTokenModule_repayBorrow_clamped(6168258700849947812277441874847792116850766383656433823946679);
    
    }
}
