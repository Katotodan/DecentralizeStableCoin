//SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import { Test } from "forge-std/Test.sol";
import { DSCEngine } from "../../src/DSCEngine.sol";
import { DecentralizedStableCoin } from "../../src/DecentralizedStableCoin.sol";
import { HelperConfig } from "../../script/HelperConfig.s.sol";
import { DeployDSC } from "../../script/DeployDSC.s.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { ERC20Mock } from
    "@chainlink/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/mocks/ERC20Mock.sol";

contract DSCengineTest is Test {
    DSCEngine dscEngine;
    DecentralizedStableCoin dsc;
    HelperConfig config;
    address public ethUsdPriceFeed;
    address public weth;
    address public USER = makeAddr("user");
    uint256 public constant AMOUNT_COLLATERAL = 10 ether;
    uint256 public constant STARTING_DSC_MINT = 10 ether;

    function setUp() public {
        (dsc, dscEngine, config) = new DeployDSC().run();
        (ethUsdPriceFeed,, weth,,) = config.activeNetworkConfig();
        ERC20Mock(weth).mint(USER, STARTING_DSC_MINT);
    }
    ///////////////////////////
    // Modifiers /////////////
    ///////////// ////////////

    modifier depositCollateral() {
        vm.startPrank(USER);
        IERC20(weth).approve(address(dscEngine), AMOUNT_COLLATERAL);
        dscEngine.depositCollateral(weth, AMOUNT_COLLATERAL);
        vm.stopPrank();
        _;
    }

    ///////////////////////////
    /// Constructor Tests ////
    ///////////////////////////
    function testDSCEngineRevertsIfTokenAndPriceFeedLengthMismatch() public {
        address[] memory tokenAddresses = new address[](1);
        address[] memory priceFeedAddresses = new address[](2);
        tokenAddresses[0] = weth;
        priceFeedAddresses[0] = ethUsdPriceFeed;
        priceFeedAddresses[1] = ethUsdPriceFeed;

        vm.expectRevert(DSCEngine.DSCEngine__TokenAndPriceFeedLengthMismatch.selector);
        new DSCEngine(tokenAddresses, priceFeedAddresses, address(dsc));
    }

    //////////////////////////
    // Price Feed Tests //
    //////////////////////////

    function testGetTokenAmountFromUsd() public {
        // Arrange

        uint256 amount = 100 ether;
        // 1 ETH = 2000 USD
        // Where is the 2000 coming from? -> from the mock deployed in the HelperConfig
        uint256 expectedEther = 0.05 ether; // in 18 decimal places 100/2000 = 0.05 ETH
        // Act
        uint256 actualEth = dscEngine.getTokenAmountFromUsd(weth, amount); //address _token, uint256 _usdAmountInWei
        // Assert
        assertEq(actualEth, expectedEther);
    }

    function testGetUsdValue() public {
        // Arrange
        uint256 amount = 15e18; // 15 ETH
        // 15 ETH * 2000 USD/ETH = 30,000 USD
        uint256 expectedUsd = 30_000e18;
        // Act
        uint256 usdValue = dscEngine.getUsdValue(weth, amount); // ETH address
        // Assert
        assertEq(usdValue, expectedUsd); // 15,000 USD (      ETH price is 2000 USD)
    }

    //////////////////////////////
    // Deposit collateral Tests //
    //////////////////////////////

    function testDepositCollateral() public {
        vm.startPrank(USER);
        IERC20(weth).approve(address(dscEngine), AMOUNT_COLLATERAL);

        vm.expectRevert(DSCEngine.DSCEngine__AmountMustBeMoreThanZero.selector);
        dscEngine.depositCollateral(weth, 0);
        vm.stopPrank();
    }

    function testRevertWithUnapprovedCollateral() public {
        ERC20Mock ranToken = new ERC20Mock("RAN", "RAN", USER, AMOUNT_COLLATERAL);
        vm.startPrank(USER);
        vm.expectRevert(DSCEngine.DSCEngine__NotAllowedToken.selector);
        dscEngine.depositCollateral(address(ranToken), AMOUNT_COLLATERAL);
        vm.stopPrank();
    }

    function testCanDepositCollateralAndGetAccountInfo() public depositCollateral {
        (uint256 totalDscMinted, uint256 collateralValueInUsd) = dscEngine.getAccountInformation(USER);

        uint256 expectedDscMinted = 0;
        uint256 expectedCollateralValueInUsd = dscEngine.getTokenAmountFromUsd(weth, collateralValueInUsd); // 10 ETH

        assertEq(totalDscMinted, expectedDscMinted);
        // 10 ETH * 2000 USD/ETH = 20,000 USD
        assertEq(AMOUNT_COLLATERAL, expectedCollateralValueInUsd);
    }

    //////////////////////////////////
    // Test DecentralizedStableCoin //
    //////////////////////////////////

    function testDscInitializedWithCorrectNameAndSymbol() public {
        assertEq(dsc.name(), "DecentralizedStableCoin");
        assertEq(dsc.symbol(), "DSC");
    }

    function testDscRevertMintWithDifferentOwner() public depositCollateral {
        vm.startPrank(USER);
        vm.expectRevert();
        dsc.mint(USER, STARTING_DSC_MINT);
        vm.stopPrank();
    }

    function testDscMint() public {
        vm.startPrank(address(dscEngine));
        bool mintSuccess = dsc.mint(USER, STARTING_DSC_MINT);
        assertTrue(mintSuccess);
        uint256 userBalance = dsc.balanceOf(USER);
        assertEq(userBalance, STARTING_DSC_MINT);
        vm.stopPrank();
    }

    function testDscFailBurnWithNoBalance() public {
        vm.startPrank(address(dscEngine));
        vm.expectRevert(DecentralizedStableCoin.DecentralizedStableCoin__BurnAmountExceedsBalance.selector);
        dsc.burn(STARTING_DSC_MINT);
        vm.stopPrank();
    }

    function testDscBurn() public {
        vm.startPrank(address(dscEngine));
        dsc.mint(address(dscEngine), STARTING_DSC_MINT);
        dsc.burn(STARTING_DSC_MINT);
        uint256 dscEngineBalance = dsc.balanceOf(address(dscEngine));
        assertEq(dscEngineBalance, 0);
        vm.stopPrank();
    }
}
