-   mint & deposit should increase the underlying balance of the PTokenModule & its totalSupply (`$.totalSupply`),
    but should also increase (`PTokenData storage $ = _getPTokenStorage();`, `$.accountTokens[onBehalfOf]`)
-   if a user is in a market (`RiskEngineData storage $ = _getRiskEngineStorage();
      Market storage marketToJoin = $.markets[address(pToken)];`)
    (`marketToJoin.collateralMembership[supplier]` or `marketToJoin.borrowMembership[supplier]`),
    asset must be here (`mapping(address => IPToken[]) accountAssets;`)
-   If there are shares minted (totalSupply more than 0), there should be underlying assets backing it.
-   redeem & withdraw should reduce the underlying balance of the PTokenModule & its totalSupply.
-   borrow should reduce the underlying balance of the PTokenModule by the borrow amount without reducing totalSupply
    & increase the borrow principal of the borrower (`PTokenData storage $ = _getPTokenStorage()`
    `$.accountBorrows[onBehalfOf].principal`) also the interestIndex should be the current borrowIndex
    (`$.accountBorrows[onBehalfOf].interestIndex = $.borrowIndex;`).

`getCash()` will get the underlying asset balance of the vault.

Ptoken

-   totalCash + totalBorrows must be greater than totalReserves
-   (totalCash + totalBorrows - totalReserves) must be greater than totalSupply else exchangeRate returns 0

-   if `data.baseRatePerSecond = baseRate / SECONDS_PER_YEAR;` > 0
    & `data.firstKink = firstKink;` > 0 then `data.multiplierPerSecond` must be greater than 0

CHECKS

-   this function `getHypotheticalAccountLiquidityInternal` which returns `(ERROR, uint accountLiquidity, uint accountShortfall)`
    can tell if an account is due for liquidation
-   borrower's shortfall must reduce after liquidation
