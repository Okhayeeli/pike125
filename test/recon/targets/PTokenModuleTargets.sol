// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

import {BaseTargetFunctions} from "@chimera/BaseTargetFunctions.sol";
import {BeforeAfter} from "../BeforeAfter.sol";
import {Properties} from "../Properties.sol";
// Chimera deps
import {vm} from "@chimera/Hevm.sol";

// Helpers
import {Panic} from "@recon/Panic.sol";

import "src/pike-market/modules/pToken/PTokenModule.sol";
import {MockERC20} from "@recon/MockERC20.sol";
import "src/oracles/interfaces/IOracleEngine.sol";

abstract contract PTokenModuleTargets is BaseTargetFunctions, Properties {
    /// CUSTOM TARGET FUNCTIONS - Add your own target functions here ///

    function changeActor(uint256 ent) public {
        ent = between(ent, 1, _getActors().length + 1);
        _switchActor(ent);
    }

    function pTokenModule_deposit_clamped(uint256 mintAmount, address receiver)
        public
        asActor
        updateGhostsWithType(OpType.DEPOSIT)
    {
        address _cActor = _getActor();
        require(receiver != address(0));
        mintAmount = between(mintAmount, 1, MockERC20(underlyingAsset).balanceOf(_cActor));
        pTokenModule.deposit(mintAmount, receiver);
    }

    function pTokenModule_mint_clamped(uint256 tokenAmount, address receiver)
        public
        asActor
        updateGhostsWithType(OpType.MINT)
    {
        require(receiver != address(0));
        address _cActor = _getActor();
        require(
            pTokenModule.previewMint(tokenAmount) > 0
                && pTokenModule.previewMint(tokenAmount)
                    <= MockERC20(underlyingAsset).balanceOf(_cActor)
        );
        tokenAmount = between(tokenAmount, 1, tokenAmount);
        pTokenModule.mint(tokenAmount, receiver);
    }

    function pTokenModule_transfer_clamped(address dst, uint256 amount) public asActor {
        address _cActor = _getActor();
        require(pTokenModule.balanceOf(_cActor) > 0);
        amount = between(amount, 0, pTokenModule.balanceOf(_cActor));
        require(dst != address(0));
        pTokenModule.transfer(dst, amount);
    }

    function pTokenModule_transferFrom_clamped(address src, address dst, uint256 amount)
        public
        asActor
    {
        require(src != address(0));
        require(dst != address(0));
        require(pTokenModule.allowance(src, dst) >= amount);
        amount = between(amount, 0, pTokenModule.balanceOf(src));
        pTokenModule.transferFrom(src, dst, amount);
    }

    function pTokenModule_borrow_clamped(uint256 borrowAmount)
        public
        asActor
        updateGhostsWithType(OpType.BORROW)
    {
        address _cActor = _getActor();

        // Bound borrowAmount to available cash to avoid BorrowCashNotAvailable
        borrowAmount = between(borrowAmount, 0, pTokenModule.getCash());

        // Always deposit to ensure sufficient collateral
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
        if (depositAmount > 0) {
            pTokenModule.deposit(depositAmount, _cActor);
        }

        borrowAmount = between(borrowAmount, 0, pTokenModule.getCash());
        (,, uint256 shortfall) = IRiskEngine(address(riskEngineModule))
            .getHypotheticalAccountLiquidity(_cActor, address(pTokenModule), 0, borrowAmount);
        require(shortfall == 0);

        pTokenModule.borrow(borrowAmount);
    }

    function pTokenModule_borrowOnBehalfOf_clamped(
        address onBehalfOf,
        uint256 borrowAmount
    ) public asActor {
        require(onBehalfOf != address(0));
        address _cActor = _getActor();

        // Bound borrowAmount to available cash
        borrowAmount = between(borrowAmount, 0, pTokenModule.getCash());
        vm.stopPrank();

        // Ensure delegate permission
        IRiskEngine riskEngine = IRiskEngine(address(riskEngineModule));
        if (!riskEngine.delegateAllowed(onBehalfOf, _cActor)) {
            vm.startPrank(onBehalfOf);
            riskEngine.updateDelegate(_cActor, true);
            vm.stopPrank();
        }

        // Deposit collateral for onBehalfOf
        uint256 collateralFactor = 745_000_000_000_000_000; // 7.45e17
        uint256 exchangeRate = pTokenModule.exchangeRateStored(); // 2e14
        uint256 oraclePrice = IOracleEngine(riskEngine.oracle()).getUnderlyingPrice(
            IPToken(address(pTokenModule))
        );
        uint256 tokensToDenom = (oraclePrice * collateralFactor * exchangeRate) / 1e36;
        uint256 depositAmount = (borrowAmount + tokensToDenom - 1) / tokensToDenom;

        // Mint tokens to _cActor if needed
        uint256 actorBalance = MockERC20(underlyingAsset).balanceOf(_cActor);
        if (actorBalance < depositAmount) {
            vm.startPrank(ADMIN);
            MockERC20(underlyingAsset).mint(_cActor, depositAmount - actorBalance);
            vm.stopPrank();
        }

        // Bound deposit to _cActor’s balance
        depositAmount =
            between(depositAmount, 1, MockERC20(underlyingAsset).balanceOf(_cActor));
        if (depositAmount > 0) {
            vm.startPrank(_cActor);
            pTokenModule.deposit(depositAmount, onBehalfOf);
            vm.stopPrank();
        }

        // Check liquidity for onBehalfOf
        (,, uint256 shortfall) = riskEngine.getHypotheticalAccountLiquidity(
            onBehalfOf, address(pTokenModule), 0, borrowAmount
        );
        require(shortfall == 0);

        // Attempt borrow
        vm.startPrank(_cActor);
        pTokenModule.borrowOnBehalfOf(onBehalfOf, borrowAmount);
        vm.stopPrank();
    }

    function pTokenModule_repayBorrow_clamped(uint256 repayAmount)
        public
        asActor
        updateGhostsWithType(OpType.REPAY_BORROW)
    {
        address _cActor = _getActor();
        (, uint256 borrowBalance,) = pTokenModule.getAccountSnapshot(_cActor);
        require(borrowBalance > 0);
        repayAmount = between(repayAmount, 0, borrowBalance);

        if (borrowBalance > MockERC20(underlyingAsset).balanceOf(_cActor)) {
            MockERC20(underlyingAsset).mint(
                _cActor, borrowBalance - MockERC20(underlyingAsset).balanceOf(_cActor)
            );
        }

        pTokenModule.repayBorrow(repayAmount);
    }

    function pTokenModule_repayBorrowOnBehalfOf_clamped(
        address onBehalfOf,
        uint256 repayAmount
    ) public asActor updateGhostsWithType(OpType.REPAY_BORROW) {
        require(onBehalfOf != address(0));
        address _cActor = _getActor();

        (, uint256 borrowBalance,) = pTokenModule.getAccountSnapshot(onBehalfOf);
        require(borrowBalance > 0);
        repayAmount = between(repayAmount, 0, borrowBalance);

        if (borrowBalance > MockERC20(underlyingAsset).balanceOf(_cActor)) {
            MockERC20(underlyingAsset).mint(
                _cActor, borrowBalance - MockERC20(underlyingAsset).balanceOf(_cActor)
            );
        }

        pTokenModule.repayBorrowOnBehalfOf(onBehalfOf, repayAmount);
    }

    function pTokenModule_redeem_clamped(
        uint256 redeemTokens,
        address receiver,
        address owner
    ) public asActor updateGhostsWithType(OpType.REDEEM) {
        address _cActor = _getActor();
        owner = _cActor;
        receiver = _cActor;

        uint256 amountToDeposit;
        amountToDeposit = between(0, 1, MockERC20(underlyingAsset).balanceOf(_cActor));

        pTokenModule.deposit(amountToDeposit, owner);

        (uint256 tokensBalance,,) = pTokenModule.getAccountSnapshot(owner);
        require(tokensBalance > 0);

        redeemTokens = between(redeemTokens, 0, tokensBalance);

        pTokenModule.redeem(redeemTokens, receiver, owner);
    }

    function pTokenModule_withdraw_clamped(
        uint256 redeemAmount,
        address receiver,
        address owner
    ) public asActor updateGhostsWithType(OpType.WITHDRAW) {
        address _cActor = _getActor();
        owner = _cActor;
        receiver = _cActor;

        uint256 amountToDeposit;
        amountToDeposit = between(0, 1, MockERC20(underlyingAsset).balanceOf(_cActor));

        pTokenModule.deposit(amountToDeposit, owner);

        uint256 actorBalance = pTokenModule.balanceOf(owner);

        actorBalance = between(actorBalance, 1, actorBalance);

        uint256 tokensBalance = pTokenModule.previewRedeem(actorBalance);
        require(tokensBalance > 0);

        redeemAmount = between(redeemAmount, 0, tokensBalance);

        pTokenModule.withdraw(redeemAmount, receiver, owner);
    }

    /// AUTO GENERATED TARGET FUNCTIONS - WARNING: DO NOT DELETE OR MODIFY THIS LINE ///

    function pTokenModule_accrueInterest() public asActor {
        pTokenModule.accrueInterest();
    }

    // function pTokenModule_addReserves(uint256 addAmount) public asActor {
    //     pTokenModule.addReserves(addAmount);
    // }

    function pTokenModule_approve(address spender, uint256 amount) public asActor {
        pTokenModule.approve(spender, amount);
    }

    function pTokenModule_borrow(uint256 borrowAmount)
        public
        asActor
        updateGhostsWithType(OpType.BORROW)
    {
        pTokenModule.borrow(borrowAmount);
    }

    function pTokenModule_borrowOnBehalfOf(address onBehalfOf, uint256 borrowAmount)
        public
        asActor
        updateGhostsWithType(OpType.BORROW)
    {
        pTokenModule.borrowOnBehalfOf(onBehalfOf, borrowAmount);
    }

    function pTokenModule_deposit(uint256 mintAmount, address receiver)
        public
        asActor
        updateGhostsWithType(OpType.DEPOSIT)
    {
        pTokenModule.deposit(mintAmount, receiver);
    }

    function pTokenModule_initialize(
        address underlying_,
        IRiskEngine riskEngine_,
        uint256 initialExchangeRateMantissa_,
        uint256 reserveFactorMantissa_,
        uint256 protocolSeizeShareMantissa_,
        uint256 borrowRateMaxMantissa_,
        string memory name_,
        string memory symbol_,
        uint8 decimals_
    ) public asActor {
        pTokenModule.initialize(
            underlying_,
            riskEngine_,
            initialExchangeRateMantissa_,
            reserveFactorMantissa_,
            protocolSeizeShareMantissa_,
            borrowRateMaxMantissa_,
            name_,
            symbol_,
            decimals_
        );
    }

    function pTokenModule_liquidateBorrow(
        address borrower,
        uint256 repayAmount,
        IPToken pTokenCollateral
    ) public asActor updateGhostsWithType(OpType.LIQUIDATE) {
        pTokenModule.liquidateBorrow(borrower, repayAmount, pTokenCollateral);
    }

    function pTokenModule_mint(uint256 tokenAmount, address receiver)
        public
        asActor
        updateGhostsWithType(OpType.MINT)
    {
        pTokenModule.mint(tokenAmount, receiver);
    }

    function pTokenModule_redeem(uint256 redeemTokens, address receiver, address owner)
        public
        asActor
        updateGhostsWithType(OpType.REDEEM)
    {
        pTokenModule.redeem(redeemTokens, receiver, owner);
    }

    function pTokenModule_reduceReservesConfigurator(uint256 reduceAmount)
        public
        asAdmin
    {
        pTokenModule.reduceReservesConfigurator(reduceAmount);
    }

    function pTokenModule_reduceReservesEmergency(uint256 reduceAmount) public asAdmin {
        pTokenModule.reduceReservesEmergency(reduceAmount);
    }

    function pTokenModule_reduceReservesOwner(uint256 reduceAmount) public asAdmin {
        pTokenModule.reduceReservesOwner(reduceAmount);
    }

    // function pTokenModule_repayBorrow(uint256 repayAmount) public asActor {
    //     pTokenModule.repayBorrow(repayAmount);
    // }

    // function pTokenModule_repayBorrowOnBehalfOf(address onBehalfOf, uint256 repayAmount)
    //     public
    //     asActor
    // {
    //     pTokenModule.repayBorrowOnBehalfOf(onBehalfOf, repayAmount);
    // }

    function pTokenModule_seize(address liquidator, address borrower, uint256 seizeTokens)
        public
        asActor
    {
        pTokenModule.seize(liquidator, borrower, seizeTokens);
    }

    function pTokenModule_setBorrowRateMax(uint256 newBorrowRateMaxMantissa)
        public
        asActor
    {
        pTokenModule.setBorrowRateMax(newBorrowRateMaxMantissa);
    }

    function pTokenModule_setProtocolSeizeShare(uint256 newProtocolSeizeShareMantissa)
        public
        asActor
    {
        pTokenModule.setProtocolSeizeShare(newProtocolSeizeShareMantissa);
    }

    function pTokenModule_setReserveFactor(uint256 newReserveFactorMantissa)
        public
        asActor
    {
        pTokenModule.setReserveFactor(newReserveFactorMantissa);
    }

    function pTokenModule_sweepToken(IERC20 token) public asActor {
        pTokenModule.sweepToken(token);
    }

    function pTokenModule_transfer(address dst, uint256 amount) public asActor {
        pTokenModule.transfer(dst, amount);
    }

    function pTokenModule_transferFrom(address src, address dst, uint256 amount)
        public
        asActor
    {
        pTokenModule.transferFrom(src, dst, amount);
    }

    function pTokenModule_withdraw(uint256 redeemAmount, address receiver, address owner)
        public
        asActor
        updateGhostsWithType(OpType.WITHDRAW)
    {
        pTokenModule.withdraw(redeemAmount, receiver, owner);
    }
}
