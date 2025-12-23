//SPDX-License-Identifier:MIT
pragma solidity 0.8.24;

import {IREBASE} from "./interfaces/IREBASE.sol";

contract vault {
    ///////////////////// error ///////////////////
    error VAULT_TRANSFERfAILED();

    IREBASE private immutable I_REBASE_TOKEN;

    ///////////////////// event ///////////////////
    event Deposited(address indexed user, uint256 indexed amount);
    event Redeemed(address indexed user, uint256 amount);

    ///////////////////// constructor ///////////////////
    constructor(IREBASE _rebaseToken) {
        I_REBASE_TOKEN = IREBASE(_rebaseToken);
    }

    ///////////////////// functions ///////////////////

    receive() external payable {}

    function deposit() external payable {
      //  uint interestRate = I_REBASE_TOKEN.getInterestRate();
        I_REBASE_TOKEN.mint(msg.sender, msg.value /*, interestRate */);
        emit Deposited(msg.sender, msg.value);
    }

    function redeem(uint256 amount) external {
        if (amount == type(uint256).max) {
            amount = I_REBASE_TOKEN.balanceOf(msg.sender);
        }
        I_REBASE_TOKEN.burn(msg.sender, amount);
        (bool success,) = payable(msg.sender).call{value: amount}("");
        if (!success) {
            revert VAULT_TRANSFERfAILED();
        }
        emit Redeemed(msg.sender, amount);
    }

    ///////////////////// get Functions ///////////////////
    function getRebaseToken() external view returns (address) {
        return address(I_REBASE_TOKEN);
    }
}
