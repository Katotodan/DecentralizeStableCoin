//SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import { DSCEngine } from "../../src/DSCEngine.sol";
import { DecentralizedStableCoin } from "../../src/DecentralizedStableCoin.sol";
import { HelperConfig } from "../../script/HelperConfig.s.sol";
import { DeployDSC } from "../../script/DeployDSC.s.sol";
import { Test } from "forge-std/Test.sol";
import { StdInvariant } from "forge-std/StdInvariant.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { Handle } from "./Handler.t.sol";

contract VariantTest is Test {
    DeployDSC deployeds;
    DSCEngine dscEngine;
    DecentralizedStableCoin dsc;
    HelperConfig helperConfig;
    address weth;
    address wbtc;
    Handle handler;

    function setUp() public {
        deployeds = new DeployDSC();
        (dsc, dscEngine, helperConfig) = deployeds.run();
        (,, weth, wbtc,) = helperConfig.activeNetworkConfig();
        targetContract(address(dscEngine));
        // The handle is for specifier test, some test could not need to be test in order to test the invariant
        // handler = new Handle(dscEngine, dsc);
        // targetContract(address(handler));
    }

    function invariant_protocolShouldHaveMoreValueThanTotalSupply() public view {
        uint256 totalSupply = dsc.totalSupply();
        uint256 totalWethDeposited = IERC20(weth).balanceOf(address(dscEngine));
        uint256 totalWbtcDeposited = IERC20(wbtc).balanceOf(address(dscEngine));
        uint256 wethValueInUsd = dscEngine.getUsdValue(weth, totalWethDeposited);
        uint256 wbtcValueInUsd = dscEngine.getUsdValue(wbtc, totalWbtcDeposited);

        assert((wethValueInUsd + wbtcValueInUsd) >= totalSupply);
    }
}
