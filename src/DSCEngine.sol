//SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import { DecentralizedStableCoin } from "./DecentralizedStableCoin.sol";
import { ReentrancyGuard } from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { AggregatorV3Interface } from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
import { OracleLib } from "./library/Oracle.sol";

contract DSCEngine is ReentrancyGuard {
    //////////////////
    // Errors //
    //////////////////
    error DSCEngine__AmountMustBeMoreThanZero();
    error DSCEngine__TokenAndPriceFeedLengthMismatch();
    error DSCEngine__NotAllowedToken();
    error DSCEngine__TransferFailed();
    error DSCEngine__MintFailed();
    error DSCEngine__BreakHealthFactor(uint256 healthFactor);
    error DSCEngine__BreakHealthOk();
    error DSCEngine__BreakHealthNotImproved();

    //////////////////
    // Types //
    //////////////////

    using OracleLib for AggregatorV3Interface;

    //////////////////
    // State variables //
    //////////////////
    uint256 private constant ADDITIONAL_FEED_PRECISION = 1e10;
    uint256 private constant PRECISION = 1e18;
    uint256 private constant LIQUIDATION_THRESHOLD = 50; // 50%
    uint256 private constant LIQUIDATION_PRECISION = 100;
    uint256 private constant MIN_HEALTH_FACTOR = 1e18; // 1x health factor
    uint256 private constant LIQUIDATION_BONUS = 10; // 10%
    uint256 private constant LIQUIDATION_BONUS_PRECISION = 100;
    mapping(address token => address priceFeed) s_priceFeeds; // token address -> price feed address
    mapping(address user => mapping(address token => uint256 amount)) s_collateralDeposited; // user address -> (token
        // address -> amount)
    mapping(address user => uint256 amountDscMinted) s_dscMinted; // user address -> amount of DSC minted
    DecentralizedStableCoin private immutable i_dsc;
    address[] private s_collateralTokens;

    //////////////////
    // Events //
    //////////////////
    event CollateralDeposited(address indexed user, address indexed token, uint256 indexed amount);
    event CollateralRedeemed(
        address indexed redeemedFrom, address indexed redeemedTo, address indexed token, uint256 amount
    );

    //////////////////
    // Modifiers //
    //////////////////
    modifier moreThanZero(uint256 _amount) {
        if (_amount == 0) {
            revert DSCEngine__AmountMustBeMoreThanZero();
        }
        _;
    }

    modifier isAllowedToken(address _tokenAddress) {
        if (_tokenAddress == address(0) || s_priceFeeds[_tokenAddress] == address(0)) {
            revert DSCEngine__NotAllowedToken();
        }
        _;
    }

    //////////////////
    // Functions //
    //////////////////
    constructor(address[] memory tokenAddresses, address[] memory priceFeedAddresses, address _dscAddress) {
        if (tokenAddresses.length != priceFeedAddresses.length) {
            revert DSCEngine__TokenAndPriceFeedLengthMismatch();
        }
        for (uint256 i = 0; i < tokenAddresses.length; i++) {
            s_priceFeeds[tokenAddresses[i]] = priceFeedAddresses[i];
            s_collateralTokens.push(tokenAddresses[i]);
        }
        i_dsc = DecentralizedStableCoin(_dscAddress);
    }

    function depositCollateralAndMintDSC(
        address tokenCollateralAddress,
        uint256 amountCollateral,
        uint256 amountDscToMint
    )
        external
    {
        // Function implementation
        depositCollateral(tokenCollateralAddress, amountCollateral);
        mintDSC(amountDscToMint);
    }
    /*
    * @param tokenCollateralAddress The address of the token to deposit as collateral
    * @param amountCollateral The amount of collateral to deposit
    */

    function depositCollateral(
        address tokenCollateralAddress,
        uint256 amountCollateral
    )
        public
        moreThanZero(amountCollateral)
        isAllowedToken(tokenCollateralAddress)
        nonReentrant
    {
        s_collateralDeposited[msg.sender][tokenCollateralAddress] += amountCollateral;
        emit CollateralDeposited(msg.sender, tokenCollateralAddress, amountCollateral);
        bool success = IERC20(tokenCollateralAddress).transferFrom(msg.sender, address(this), amountCollateral);
        if (!success) {
            revert DSCEngine__TransferFailed();
        }
    }

    function reedemCollateralForDsc(
        address tokenCollateralAddress,
        uint256 amountCollateral,
        uint256 amountDscToBurn
    )
        external
    {
        burnDSC(amountDscToBurn);
        reedemCollateral(tokenCollateralAddress, amountCollateral);
    }

    function reedemCollateral(
        address tokenCollateralAddress,
        uint256 amountCollateral
    )
        public
        moreThanZero(amountCollateral)
        nonReentrant
    {
        _redeemeCollateral(msg.sender, msg.sender, tokenCollateralAddress, amountCollateral);
        _revertIfHealthFactorIsBroken(msg.sender);
    }

    function mintDSC(uint256 _amountToMint) public moreThanZero(_amountToMint) nonReentrant {
        s_dscMinted[msg.sender] += _amountToMint;
        // If they mint too much, revert
        _revertIfHealthFactorIsBroken(msg.sender);
        bool minted = i_dsc.mint(msg.sender, _amountToMint);
        if (!minted) {
            revert DSCEngine__MintFailed();
        }
    }

    function burnDSC(uint256 amount) public moreThanZero(amount) {
        _burnDsc(amount, msg.sender, msg.sender);
        _revertIfHealthFactorIsBroken(msg.sender); // I don't know if this line is necessary and if it will ever hit ...
    }

    function liquidate(
        address collateralAddress,
        address user,
        uint256 debtToCover
    )
        external
        moreThanZero(debtToCover)
        nonReentrant
    {
        uint256 startingUserHealthFactor = _getHealthFactor(user);
        if (startingUserHealthFactor >= MIN_HEALTH_FACTOR) {
            revert DSCEngine__BreakHealthOk();
        }
        uint256 tokenAmountFromDebtToCover = getTokenAmountFromUsd(collateralAddress, debtToCover);
        // Give liquidator bonus
        uint256 bonusCollateral = (tokenAmountFromDebtToCover * LIQUIDATION_BONUS) / LIQUIDATION_BONUS_PRECISION;
        uint256 totalCollateralToRedeem = tokenAmountFromDebtToCover + bonusCollateral;
        _redeemeCollateral(user, msg.sender, collateralAddress, totalCollateralToRedeem);

        _burnDsc(debtToCover, user, msg.sender);
        uint256 endingUserHealthFactor = _getHealthFactor(user);
        if (endingUserHealthFactor <= startingUserHealthFactor) {
            revert DSCEngine__BreakHealthNotImproved();
        }
        _revertIfHealthFactorIsBroken(msg.sender);
    }

    function getHealthFactor() external view returns (uint256) {
        // Function implementation
        return 0;
    }

    //////////////////
    // Private internal functions //
    //////////////////

    function _burnDsc(uint256 amountDscToBurn, address onBehalfOf, address dscFrom) private {
        s_dscMinted[onBehalfOf] -= amountDscToBurn;
        bool burned = i_dsc.transferFrom(dscFrom, address(this), amountDscToBurn);
        if (!burned) {
            revert DSCEngine__TransferFailed();
        }
        i_dsc.burn(amountDscToBurn);
    }

    function _redeemeCollateral(
        address from,
        address to,
        address _tokenCollateralAddress,
        uint256 _amountCollateral
    )
        private
    {
        // Function implementation
        s_collateralDeposited[from][_tokenCollateralAddress] -= _amountCollateral;
        emit CollateralRedeemed(from, to, _tokenCollateralAddress, _amountCollateral);
        bool success = IERC20(_tokenCollateralAddress).transfer(to, _amountCollateral);
        if (!success) {
            revert DSCEngine__TransferFailed();
        }
    }

    function _getAccountInformation(address _user)
        internal
        view
        returns (uint256 totalDscMinted, uint256 totalCollateralValue)
    {
        // Function implementation
        totalDscMinted = s_dscMinted[_user];
        totalCollateralValue = getAccountCollateralValue(_user);
    }

    function _getHealthFactor(address _user) internal view returns (uint256) {
        // Get the total USD value of the user's collateral
        // Get the total USD value of the user's minted DSC
        (uint256 totalDscMinted, uint256 totalCollateralValue) = _getAccountInformation(_user);
        uint256 adjustedCollateralValue = (totalCollateralValue * LIQUIDATION_THRESHOLD) / LIQUIDATION_PRECISION;
        return (adjustedCollateralValue * PRECISION) / totalDscMinted;
    }

    // Revert if health factor is broken
    function _revertIfHealthFactorIsBroken(address _user) internal view {
        uint256 userHealthFactor = _getHealthFactor(_user);

        if (userHealthFactor < MIN_HEALTH_FACTOR) {
            revert DSCEngine__BreakHealthFactor(userHealthFactor);
        }
    }

    //////////////////
    // Private internal functions //
    //////////////////

    function getTokenAmountFromUsd(address _token, uint256 _usdAmountInWei) public view returns (uint256) {
        AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[_token]);
        (, int256 price,,,) = priceFeed.staleCheckLatestRoundData();

        return (_usdAmountInWei * PRECISION) / (uint256(price) * ADDITIONAL_FEED_PRECISION);
    }

    function getAccountCollateralValue(address _user) public view returns (uint256 totalCollateralValue) {
        // loop through each collateral token to get the amout a user has deposited
        for (uint256 i = 0; i < s_collateralTokens.length; i++) {
            address token = s_collateralTokens[i];
            uint256 amount = s_collateralDeposited[_user][token];
            totalCollateralValue += getUsdValue(token, amount);
        }
        return totalCollateralValue;
    }

    function getUsdValue(address _token, uint256 _amount) public view returns (uint256) {
        AggregatorV3Interface priceFeed = AggregatorV3Interface(s_priceFeeds[_token]);
        (, int256 price,,,) = priceFeed.staleCheckLatestRoundData();

        return (uint256(price) * ADDITIONAL_FEED_PRECISION * _amount) / PRECISION;
    }

    function getAccountInformation(address _user)
        external
        view
        returns (uint256 totalDscMinted, uint256 collateralValueInUsd)
    {
        (totalDscMinted, collateralValueInUsd) = _getAccountInformation(_user);
    }

    function getCollateralTokenAddresses() external view returns (address[] memory) {
        return s_collateralTokens;
    }
}
