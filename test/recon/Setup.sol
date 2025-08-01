// SPDX-License-Identifier: GPL-2.0
pragma solidity ^0.8.0;

// Chimera deps
import {BaseSetup} from "@chimera/BaseSetup.sol";
import {vm} from "@chimera/Hevm.sol";

// Managers
import {ActorManager} from "@recon/ActorManager.sol";
import {AssetManager} from "@recon/AssetManager.sol";
import {MockERC20} from "@recon/MockERC20.sol";

// Helpers
import {Utils} from "@recon/Utils.sol";

// Your deps
import "src/pike-market/modules/interestRateModel/DoubleJumpRateModel.sol";
import "test/mocks/MockOracle.sol";
import "src/oracles/OracleEngine.sol";
import "src/pike-market/modules/pToken/PTokenModule.sol";
import "src/pike-market/modules/riskEngine/RiskEngineModule.sol";
import {IRiskEngine, RiskEngineError} from "@interfaces/IRiskEngine.sol";
import {InitialModuleBundle} from "@modules/InitialModuleBundle.sol";
import {RBACModule, IRBAC} from "@modules/common/RBACModule.sol";
import {DiamondCutFacet} from "@mocks/Diamond/facets/DiamondCutFacet.sol";
import {Diamond} from "@mocks/Diamond/Diamond.sol";
import {DiamondLoupeFacet} from "@mocks/Diamond/facets/DiamondLoupeFacet.sol";
import {IDiamondCut} from "@mocks/Diamond/IDiamondCut.sol";
import {strings} from "@mocks/Diamond/libraries/Strings.sol";

abstract contract Setup is BaseSetup, ActorManager, AssetManager, Utils {
    using strings for *;

    struct PTokenInitialization {
        address underlying;
        IRiskEngine riskEngine;
        uint256 initialExchangeRate;
        uint256 reserveFactor;
        uint256 protocolSeizeShare;
        uint256 borrowRateMax;
        string name;
        string symbol;
        uint8 pTokenDecimals;
    }

    DoubleJumpRateModel doubleJumpRateModel;
    MockOracle mockOracle;
    OracleEngine oracleEngine;
    PTokenModule pTokenModule;
    RiskEngineModule riskEngineModule;

    bytes32 constant configurator_permission =
        0x434f4e464947555241544f520000000000000000000000000000000000000000;

    bytes32 constant owner_withdrawer =
        0x4f574e45525f5749544844524157455200000000000000000000000000000000;

    bytes32 constant emergency_withdrawer =
        0x454d455247454e43595f57495448445241574552000000000000000000000000;

    bytes32 constant protocol_owner =
        0x50524f544f434f4c5f4f574e4552000000000000000000000000000000000000;

    bytes32 constant supply_guard_permission =
        0x535550504c595f4341505f475541524449414e00000000000000000000000000;

    bytes32 constant borrow_guard_permission =
        0x424f52524f575f4341505f475541524449414e00000000000000000000000000;

    bytes32 constant pause_guard_permission =
        0x50415553455f475541524449414e000000000000000000000000000000000000;

    bytes32 constant reserve_manager_permission =
        0x524553455256455f4d414e414745520000000000000000000000000000000000;

    bytes32 constant reserve_withdrawer_permission =
        0x524553455256455f574954484452415745520000000000000000000000000000;

    address underlyingAsset;
    uint256 initialExchangeRate = 1e18;
    uint256 reserveFactor = 10e16;
    uint256 protocolSeizeShare = 1e16;
    uint256 borrowRateMax = 5e12;
    uint8 pTokenDecimals = 6;

    uint256 ownerShare = 30e16; //30%
    uint256 configuratorShare = 20e16; //20%
    uint256 baseRate = 0;
    uint256 initialMultiplier = 0;
    uint256 jumpMultiplierPerYear1 = 6.111111e16;
    uint256 jumpMultiplierPerYear2 = 6e18;
    uint256 kink1 = 5e16;
    uint256 kink2 = 95e16;

    uint256 closeFactor = 50e16;
    uint256 liquidationIncentive = 1.08e18;

    address ADMIN = address(24_680);
    address LIQUIDATOR = address(124_578_765);

    /// === Setup === ///
    /// This contains all calls to be performed in the tester constructor, both for Echidna and Foundry
    function setup() internal virtual override {
        underlyingAsset = _newAsset(18);
        mockOracle = new MockOracle();
        riskEngineModule = RiskEngineModule(_deployRiskEngine());
        // riskEngineModule = new RiskEngineModule();
        doubleJumpRateModel = new DoubleJumpRateModel();
        oracleEngine = new OracleEngine();
        // vm.startPrank(ADMIN);
        pTokenModule = PTokenModule(_deployPToken("PToken", "PTK", pTokenDecimals, 1e6));

        // oracleEngine.initialize(ADMIN, ADMIN);
        // vm.stopPrank();

        for (uint256 i = 10; i < 60; i++) {
            address _xActor = address(uint160(2 ** i));
            _addActor(_xActor);
        }

        for (uint256 i = 0; i < _getActors().length; i++) {
            address _xActor = _getActors()[i];
            MockERC20(underlyingAsset).mint(_xActor, type(uint128).max);
            vm.prank(_xActor);
            MockERC20(underlyingAsset).approve(address(pTokenModule), type(uint256).max);
        }
        
        MockERC20(underlyingAsset).mint(LIQUIDATOR, type(uint128).max);
        vm.prank(LIQUIDATOR);
        MockERC20(underlyingAsset).approve(address(pTokenModule), type(uint256).max);
    }

    /// === MODIFIERS === ///
    /// Prank admin and actor

    modifier asAdmin() {
        vm.startPrank(address(ADMIN));
        _;
        vm.stopPrank();
    }

    modifier asActor() {
        vm.startPrank(address(_getActor()));
        _;
        vm.stopPrank();
    }

    function _deployPToken(
        string memory name_,
        string memory symbol_,
        uint8 underlyingDecimals,
        uint256 price
    ) internal virtual returns (address) {
        IRiskEngine re = IRiskEngine(address(riskEngineModule));
        initialExchangeRate = 2 * (10 ** (8 + underlyingDecimals));

        PTokenInitialization memory initData = PTokenInitialization({
            underlying: underlyingAsset,
            riskEngine: re,
            initialExchangeRate: initialExchangeRate,
            reserveFactor: reserveFactor,
            protocolSeizeShare: protocolSeizeShare,
            borrowRateMax: borrowRateMax,
            name: name_,
            symbol: symbol_,
            pTokenDecimals: pTokenDecimals
        });

        string[] memory pTokenFacets = new string[](4);
        pTokenFacets[0] = "InitialModuleBundle";
        pTokenFacets[1] = "DoubleJumpRateModel";
        pTokenFacets[2] = "PTokenModule";
        pTokenFacets[3] = "RBACModule";

        address[] memory pTokenModulesAddresses = new address[](4);
        pTokenModulesAddresses[0] = address(new InitialModuleBundle());
        pTokenModulesAddresses[1] = address(new DoubleJumpRateModel());
        pTokenModulesAddresses[2] = address(new PTokenModule());
        pTokenModulesAddresses[3] = address(new RBACModule());

        address _pToken = _deployDiamond(pTokenFacets, pTokenModulesAddresses);

        mockOracle.setPrice(_pToken, price, MockERC20(underlyingAsset).decimals());

        InitialModuleBundle initialModuleBundle = InitialModuleBundle(_pToken);
        initialModuleBundle.initialize(ADMIN);

        vm.startPrank(ADMIN);
        PTokenModule pToken = PTokenModule(_pToken);
        pToken.initialize(
            initData.underlying,
            initData.riskEngine,
            initData.initialExchangeRate,
            initData.reserveFactor,
            initData.protocolSeizeShare,
            initData.borrowRateMax,
            initData.name,
            initData.symbol,
            initData.pTokenDecimals
        );

        IRBAC(address(re)).grantNestedPermission(configurator_permission, _pToken, ADMIN);

        // DoubleJumpRateModel interestRateModule = DoubleJumpRateModel(_pToken);
        // interestRateModule.configureInterestRateModel(
        //     baseRate,
        //     initialMultiplier,
        //     jumpMultiplierPerYear1,
        //     jumpMultiplierPerYear2,
        //     kink1,
        //     kink2
        // );

        re.supportMarket(IPToken(_pToken));
        IRiskEngine.BaseConfiguration memory config =
            IRiskEngine.BaseConfiguration(74.5e16, 84.5e16, liquidationIncentive);
        re.configureMarket(IPToken(_pToken), config);

        IPToken[] memory markets = new IPToken[](1);
        markets[0] = IPToken(_pToken);

        uint256[] memory caps = new uint256[](1);
        caps[0] = type(uint256).max;

        re.setMarketBorrowCaps(markets, caps);
        re.setMarketSupplyCaps(markets, caps);

        re.setCloseFactor(_pToken, closeFactor);

        vm.stopPrank();

        return _pToken;
    }

    function _deployRiskEngine() internal virtual returns (address) {
        string[] memory riskEngineModulesFacets = new string[](3);
        riskEngineModulesFacets[0] = "InitialModuleBundle";
        riskEngineModulesFacets[1] = "RBACModule";
        riskEngineModulesFacets[2] = "RiskEngineModule";

        address[] memory riskEngineModulesAddresses = new address[](3);
        riskEngineModulesAddresses[0] = address(new InitialModuleBundle());
        riskEngineModulesAddresses[1] = address(new RBACModule());
        riskEngineModulesAddresses[2] = address(new RiskEngineModule());

        address riskEngine =
            _deployDiamond(riskEngineModulesFacets, riskEngineModulesAddresses);
        // setRiskEngine(riskEngine);

        InitialModuleBundle initialModuleBundle = InitialModuleBundle(riskEngine);
        initialModuleBundle.initialize(ADMIN);

        vm.startPrank(ADMIN);

        IRBAC(riskEngine).grantPermission(configurator_permission, ADMIN);
        IRBAC(riskEngine).grantPermission(pause_guard_permission, ADMIN);
        IRBAC(riskEngine).grantPermission(protocol_owner, ADMIN);
        IRBAC(riskEngine).grantPermission(supply_guard_permission, ADMIN);
        IRBAC(riskEngine).grantPermission(borrow_guard_permission, ADMIN);

        IRBAC(riskEngine).grantPermission(reserve_manager_permission, ADMIN);
        IRBAC(riskEngine).grantPermission(reserve_withdrawer_permission, ADMIN);
        IRBAC(riskEngine).grantPermission(emergency_withdrawer, ADMIN);
        IRBAC(riskEngine).grantPermission(owner_withdrawer, ADMIN);

        IRiskEngine(riskEngine).setOracle(address(mockOracle));
        IRiskEngine(riskEngine).setReserveShares(30e16, 20e16);

        vm.stopPrank();

        return riskEngine;
    }

    function _deployDiamond(string[] memory facets, address[] memory facetAddresses)
        internal
        returns (address)
    {
        vm.startPrank(ADMIN);
        DiamondCutFacet diamondCutFacet = new DiamondCutFacet();

        DiamondCutFacet diamond =
            DiamondCutFacet(address(new Diamond(ADMIN, address(diamondCutFacet))));

        DiamondLoupeFacet diamondLoupeFacet = new DiamondLoupeFacet();

        bytes4[] memory diamondLoupeFacetSelectors =
            generateSelectors("DiamondLoupeFacet");

        DiamondCutFacet.FacetCut[] memory diamondLoupeFacetCut =
            new DiamondCutFacet.FacetCut[](facets.length + 1);
        diamondLoupeFacetCut[0] = IDiamondCut.FacetCut({
            facetAddress: address(diamondLoupeFacet),
            action: IDiamondCut.FacetCutAction.Add,
            functionSelectors: diamondLoupeFacetSelectors
        });

        for (uint256 i = 0; i < facets.length; i++) {
            bytes4[] memory selectors = generateSelectors(facets[i]);
            diamondLoupeFacetCut[i + 1] = IDiamondCut.FacetCut({
                facetAddress: facetAddresses[i],
                action: IDiamondCut.FacetCutAction.Add,
                functionSelectors: selectors
            });
        }

        diamond.diamondCut(diamondLoupeFacetCut, address(0), "");
        vm.stopPrank();

        return address(diamond);
    }

    function generateSelectors(string memory _facetName)
        internal
        pure
        returns (bytes4[] memory)
    {
        bytes32 facetHash = keccak256(abi.encodePacked(_facetName));

        if (facetHash == keccak256(abi.encodePacked("InitialModuleBundle"))) {
            bytes4[] memory selectors = new bytes4[](11);
            selectors[0] = bytes4(keccak256("acceptOwnership()"));
            selectors[1] = bytes4(keccak256("getImplementation()"));
            selectors[2] = bytes4(keccak256("initialize(address)"));
            selectors[3] = bytes4(keccak256("nominateNewOwner(address)"));
            selectors[4] = bytes4(keccak256("owner()"));
            selectors[5] = bytes4(keccak256("pendingOwner()"));
            selectors[6] = bytes4(keccak256("renounceNomination()"));
            selectors[7] = bytes4(keccak256("renounceOwnership()"));
            selectors[8] = bytes4(keccak256("simulateUpgradeTo(address)"));
            selectors[9] = bytes4(keccak256("transferOwnership(address)"));
            selectors[10] = bytes4(keccak256("upgradeTo(address)"));
            return selectors;
        } else if (facetHash == keccak256(abi.encodePacked("DoubleJumpRateModel"))) {
            bytes4[] memory selectors = new bytes4[](7);
            selectors[0] = bytes4(keccak256("baseRatePerSecond()"));
            selectors[1] = bytes4(
                keccak256(
                    "configureInterestRateModel(uint256,uint256,uint256,uint256,uint256,uint256)"
                )
            );
            selectors[2] = bytes4(keccak256("getBorrowRate(uint256,uint256,uint256)"));
            selectors[3] =
                bytes4(keccak256("getSupplyRate(uint256,uint256,uint256,uint256)"));
            selectors[4] = bytes4(keccak256("getUtilization(uint256,uint256,uint256)"));
            selectors[5] = bytes4(keccak256("kinks()"));
            selectors[6] = bytes4(keccak256("multipliers()"));
            return selectors;
        } else if (facetHash == keccak256(abi.encodePacked("PTokenModule"))) {
            bytes4[] memory selectors = new bytes4[](64);
            selectors[0] = bytes4(keccak256("accrualBlockTimestamp()"));
            selectors[1] = bytes4(keccak256("accrueInterest()"));
            selectors[2] = bytes4(keccak256("addReserves(uint256)"));
            selectors[3] = bytes4(keccak256("allowance(address,address)"));
            selectors[4] = bytes4(keccak256("approve(address,uint256)"));
            selectors[5] = bytes4(keccak256("asset()"));
            selectors[6] = bytes4(keccak256("balanceOf(address)"));
            selectors[7] = bytes4(keccak256("balanceOfUnderlying(address)"));
            selectors[8] = bytes4(keccak256("borrow(uint256)"));
            selectors[9] = bytes4(keccak256("borrowBalanceCurrent(address)"));
            selectors[10] = bytes4(keccak256("borrowBalanceStored(address)"));
            selectors[11] = bytes4(keccak256("borrowIndex()"));
            selectors[12] = bytes4(keccak256("borrowOnBehalfOf(address,uint256)"));
            selectors[13] = bytes4(keccak256("borrowRateMaxMantissa()"));
            selectors[14] = bytes4(keccak256("borrowRatePerSecond()"));
            selectors[15] = bytes4(keccak256("configuratorReserves()"));
            selectors[16] = bytes4(keccak256("configuratorReservesCurrent()"));
            selectors[17] = bytes4(keccak256("convertToAssets(uint256)"));
            selectors[18] = bytes4(keccak256("convertToShares(uint256)"));
            selectors[19] = bytes4(keccak256("decimals()"));
            selectors[20] = bytes4(keccak256("deposit(uint256,address)"));
            selectors[21] = bytes4(keccak256("exchangeRateCurrent()"));
            selectors[22] = bytes4(keccak256("exchangeRateStored()"));
            selectors[23] = bytes4(keccak256("getAccountSnapshot(address)"));
            selectors[24] = bytes4(keccak256("getCash()"));
            selectors[25] = bytes4(keccak256("initialExchangeRate()"));
            selectors[26] = bytes4(
                keccak256(
                    "initialize(address,address,uint256,uint256,uint256,uint256,string,string,uint8)"
                )
            );
            selectors[27] = bytes4(keccak256("liquidateBorrow(address,uint256,address)"));
            selectors[28] = bytes4(keccak256("maxDeposit(address)"));
            selectors[29] = bytes4(keccak256("maxMint(address)"));
            selectors[30] = bytes4(keccak256("maxRedeem(address)"));
            selectors[31] = bytes4(keccak256("maxWithdraw(address)"));
            selectors[32] = bytes4(keccak256("mint(uint256,address)"));
            selectors[33] = bytes4(keccak256("name()"));
            selectors[34] = bytes4(keccak256("ownerReserves()"));
            selectors[35] = bytes4(keccak256("ownerReservesCurrent()"));
            selectors[36] = bytes4(keccak256("previewDeposit(uint256)"));
            selectors[37] = bytes4(keccak256("previewMint(uint256)"));
            selectors[38] = bytes4(keccak256("previewRedeem(uint256)"));
            selectors[39] = bytes4(keccak256("previewWithdraw(uint256)"));
            selectors[40] = bytes4(keccak256("protocolSeizeShareMantissa()"));
            selectors[41] = bytes4(keccak256("redeem(uint256,address,address)"));
            selectors[42] = bytes4(keccak256("reduceReservesConfigurator(uint256)"));
            selectors[43] = bytes4(keccak256("reduceReservesEmergency(uint256)"));
            selectors[44] = bytes4(keccak256("reduceReservesOwner(uint256)"));
            selectors[45] = bytes4(keccak256("repayBorrow(uint256)"));
            selectors[46] = bytes4(keccak256("repayBorrowOnBehalfOf(address,uint256)"));
            selectors[47] = bytes4(keccak256("reserveFactorMantissa()"));
            selectors[48] = bytes4(keccak256("riskEngine()"));
            selectors[49] = bytes4(keccak256("seize(address,address,uint256)"));
            selectors[50] = bytes4(keccak256("setBorrowRateMax(uint256)"));
            selectors[51] = bytes4(keccak256("setProtocolSeizeShare(uint256)"));
            selectors[52] = bytes4(keccak256("setReserveFactor(uint256)"));
            selectors[53] = bytes4(keccak256("supplyRatePerSecond()"));
            selectors[54] = bytes4(keccak256("sweepToken(address)"));
            selectors[55] = bytes4(keccak256("symbol()"));
            selectors[56] = bytes4(keccak256("totalAssets()"));
            selectors[57] = bytes4(keccak256("totalBorrows()"));
            selectors[58] = bytes4(keccak256("totalBorrowsCurrent()"));
            selectors[59] = bytes4(keccak256("totalReserves()"));
            selectors[60] = bytes4(keccak256("totalSupply()"));
            selectors[61] = bytes4(keccak256("transfer(address,uint256)"));
            selectors[62] = bytes4(keccak256("transferFrom(address,address,uint256)"));
            selectors[63] = bytes4(keccak256("withdraw(uint256,address,address)"));
            return selectors;
        } else if (facetHash == keccak256(abi.encodePacked("RBACModule"))) {
            bytes4[] memory selectors = new bytes4[](6);
            selectors[0] =
                bytes4(keccak256("grantNestedPermission(bytes32,address,address)"));
            selectors[1] = bytes4(keccak256("grantPermission(bytes32,address)"));
            selectors[2] =
                bytes4(keccak256("hasNestedPermission(bytes32,address,address)"));
            selectors[3] = bytes4(keccak256("hasPermission(bytes32,address)"));
            selectors[4] =
                bytes4(keccak256("revokeNestedPermission(bytes32,address,address)"));
            selectors[5] = bytes4(keccak256("revokePermission(bytes32,address)"));
            return selectors;
        } else if (facetHash == keccak256(abi.encodePacked("RiskEngineModule"))) {
            bytes4[] memory selectors = new bytes4[](47);
            selectors[0] = bytes4(keccak256("accountCategory(address)"));
            selectors[1] = bytes4(keccak256("borrowAllowed(address,address,uint256)"));
            selectors[2] = bytes4(keccak256("borrowCap(address)"));
            selectors[3] = bytes4(keccak256("checkBorrowMembership(address,address)"));
            selectors[4] = bytes4(keccak256("checkCollateralMembership(address,address)"));
            selectors[5] = bytes4(keccak256("closeFactor(address)"));
            selectors[6] = bytes4(keccak256("collateralFactor(uint8,address)"));
            selectors[7] =
                bytes4(keccak256("configureEMode(uint8,(uint256,uint256,uint256))"));
            selectors[8] =
                bytes4(keccak256("configureMarket(address,(uint256,uint256,uint256))"));
            selectors[9] = bytes4(keccak256("delegateAllowed(address,address)"));
            selectors[10] = bytes4(keccak256("emodeMarkets(uint8)"));
            selectors[11] = bytes4(keccak256("enterMarkets(address[])"));
            selectors[12] = bytes4(keccak256("exitMarket(address)"));
            selectors[13] = bytes4(keccak256("getAccountBorrowLiquidity(address)"));
            selectors[14] = bytes4(keccak256("getAccountLiquidity(address)"));
            selectors[15] = bytes4(keccak256("getAllMarkets()"));
            selectors[16] = bytes4(keccak256("getAssetsIn(address)"));
            selectors[17] = bytes4(
                keccak256(
                    "getHypotheticalAccountLiquidity(address,address,uint256,uint256)"
                )
            );
            selectors[18] = bytes4(keccak256("getReserveShares()"));
            selectors[19] = bytes4(keccak256("isDeprecated(address)"));
            selectors[20] = bytes4(
                keccak256("liquidateBorrowAllowed(address,address,address,uint256)")
            );
            selectors[21] = bytes4(
                keccak256(
                    "liquidateCalculateSeizeTokens(address,address,address,uint256)"
                )
            );
            selectors[22] = bytes4(keccak256("liquidationIncentive(uint8,address)"));
            selectors[23] = bytes4(keccak256("liquidationThreshold(uint8,address)"));
            selectors[24] = bytes4(keccak256("maxWithdraw(address,address)"));
            selectors[25] = bytes4(keccak256("mintAllowed(address,address,uint256)"));
            selectors[26] = bytes4(keccak256("mintVerify(address)"));
            selectors[27] = bytes4(keccak256("oracle()"));
            selectors[28] = bytes4(keccak256("redeemAllowed(address,address,uint256)"));
            selectors[29] = bytes4(keccak256("repayBorrowAllowed(address)"));
            selectors[30] = bytes4(keccak256("repayBorrowVerify(address,address)"));
            selectors[31] = bytes4(keccak256("seizeAllowed(address,address)"));
            selectors[32] = bytes4(keccak256("setBorrowPaused(address,bool)"));
            selectors[33] = bytes4(keccak256("setCloseFactor(address,uint256)"));
            selectors[34] = bytes4(keccak256("setMarketBorrowCaps(address[],uint256[])"));
            selectors[35] = bytes4(keccak256("setMarketSupplyCaps(address[],uint256[])"));
            selectors[36] = bytes4(keccak256("setMintPaused(address,bool)"));
            selectors[37] = bytes4(keccak256("setOracle(address)"));
            selectors[38] = bytes4(keccak256("setReserveShares(uint256,uint256)"));
            selectors[39] = bytes4(keccak256("setSeizePaused(bool)"));
            selectors[40] = bytes4(keccak256("setTransferPaused(bool)"));
            selectors[41] = bytes4(keccak256("supplyCap(address)"));
            selectors[42] =
                bytes4(keccak256("supportEMode(uint8,bool,address[],bool[],bool[])"));
            selectors[43] = bytes4(keccak256("supportMarket(address)"));
            selectors[44] = bytes4(keccak256("switchEMode(uint8)"));
            selectors[45] = bytes4(keccak256("transferAllowed(address,address,uint256)"));
            selectors[46] = bytes4(keccak256("updateDelegate(address,bool)"));
            return selectors;
        } else if (facetHash == keccak256(abi.encodePacked("DiamondLoupeFacet"))) {
            bytes4[] memory selectors = new bytes4[](4);
            selectors[0] = bytes4(keccak256("facetAddress(bytes4)"));
            selectors[1] = bytes4(keccak256("facetAddresses()"));
            selectors[2] = bytes4(keccak256("facetFunctionSelectors(address)"));
            selectors[3] = bytes4(keccak256("facets()"));
            return selectors;
        } else {
            revert("Unknown facet");
        }
    }

    // function generateSelectors(string memory _facetName)
    //     internal
    //     returns (bytes4[] memory)
    // {
    //     string[] memory cmd = new string[](4);
    //     cmd[0] = "forge";
    //     cmd[1] = "inspect";
    //     cmd[2] = _facetName;
    //     cmd[3] = "methods";
    //     string memory st = string(vm.ffi(cmd));

    //     strings.slice memory s = st.toSlice();
    //     strings.slice memory nl = "\n".toSlice();

    //     // Skip traces
    //     while (s.contains("TRACE".toSlice())) {
    //         s.split(nl);
    //     }

    //     // Skip to the actual data
    //     while (!s.contains("+=".toSlice())) {
    //         s.split(nl);
    //     }
    //     s.split(nl); // Skip the separator line

    //     // Count valid lines
    //     uint256 count = 0;
    //     strings.slice memory tempSlice = s.copy();
    //     while (!tempSlice.empty()) {
    //         strings.slice memory line = tempSlice.split(nl);
    //         if (
    //             line.contains("|".toSlice()) && !line.contains("+--".toSlice())
    //                 && !line.contains("Identifier".toSlice())
    //         ) {
    //             count++;
    //         }
    //     }

    //     require(count > 0, "No selectors found");
    //     bytes4[] memory selectors = new bytes4[](count);

    //     // Extract selectors
    //     uint256 i = 0;
    //     while (!s.empty() && i < count) {
    //         strings.slice memory line = s.split(nl);
    //         if (
    //             !line.contains("|".toSlice()) || line.contains("+--".toSlice())
    //                 || line.contains("Identifier".toSlice())
    //         ) continue;

    //         // Get the last column (selector)
    //         strings.slice memory parts = line.copy();
    //         strings.slice memory lastPart;
    //         while (parts.contains("|".toSlice())) {
    //             lastPart = parts.split("|".toSlice());
    //         }

    //         // Clean up whitespace
    //         strings.slice memory space = " ".toSlice();
    //         while (lastPart.startsWith(space)) {
    //             lastPart.split(space);
    //         }
    //         while (lastPart.endsWith(space)) {
    //             lastPart = lastPart.until(space);
    //         }

    //         string memory selStr = lastPart.toString();
    //         if (bytes(selStr).length > 0) {
    //             // Convert hex string to bytes4
    //             bytes memory b = bytes(selStr);
    //             require(b.length == 8, "Invalid selector length");

    //             uint32 raw = 0;
    //             for (uint32 j = 0; j < 8; j++) {
    //                 uint8 digit = uint8(b[j]);
    //                 // Convert hex char to value
    //                 if (digit >= 48 && digit <= 57) digit -= 48; // 0-9

    //                 else if (digit >= 97 && digit <= 102) digit = digit - 97 + 10; // a-f

    //                 else if (digit >= 65 && digit <= 70) digit = digit - 65 + 10; // A-F

    //                 else revert("Invalid hex character");

    //                 raw |= uint32(digit) << ((7 - j) * 4);
    //             }

    //             selectors[i] = bytes4(raw);
    //             i++;
    //         }
    //     }

    //     require(i == count, "Selector count mismatch");
    //     return selectors;
    // }
}
