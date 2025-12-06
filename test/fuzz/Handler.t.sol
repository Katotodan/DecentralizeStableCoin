//SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import "forge-std/Test.sol";
import { DSCEngine } from "../../src/DSCEngine.sol";
import { DecentralizedStableCoin } from "../../src/DecentralizedStableCoin.sol";
import { ERC20Mock } from
    "@chainlink/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/mocks/ERC20Mock.sol";

contract Handle is Test {
    DSCEngine dsce;
    DecentralizedStableCoin dsc;
    ERC20Mock weth;
    ERC20Mock wbtc;
    uint256 public constant MAX_DEPOSIT_SIZE = type(uint96).max;

    constructor(DSCEngine _dsce, DecentralizedStableCoin _dsc) {
        dsce = _dsce;
        dsc = _dsc;
        address[] memory collateralAddresses = dsce.getCollateralTokenAddresses();
        weth = ERC20Mock(collateralAddresses[0]);
        wbtc = ERC20Mock(collateralAddresses[1]);
    }
    // Redeem Collateral

    // function depositCollateral(uint256 collateralSeed, uint256 amount) public {
    //     ERC20Mock collateral = _getCollateralFromCollateralSeed(collateralSeed);
    //     amount = bound(amount, 1, MAX_DEPOSIT_SIZE);
    //     vm.startPrank(msg.sender);
    //     collateral.mint(msg.sender, amount);
    //     collateral.approve(address(dsce), amount);
    //     // First deposit the collateral so the engine has a balance to redeem from
    //     dsce.depositCollateral(address(collateral), amount);
    //     vm.stopPrank();
    // }

    // function redeemCollateral(uint256 collateralSeed, uint256 amount) public {

    // }

    function redeemCollateral(uint256 collateralSeed, uint256 amountCollateral) public {
        amountCollateral = bound(amountCollateral, 0, MAX_DEPOSIT_SIZE);
        ERC20Mock collateral = _getCollateralFromSeed(collateralSeed);
        dsce.reedemCollateral(address(collateral), amountCollateral);
    }

    function _getCollateralFromSeed(uint256 collateralSeed) private view returns (ERC20Mock) {
        uint256 modulo = collateralSeed % 2;
        return ERC20Mock(modulo == 0 ? weth : wbtc);
    }
}
