//SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test, console} from "forge-std/Test.sol";
import {rebaseToken} from "../src/rebaseToken.sol";
import {vault} from "../src/vault.sol";
import {IREBASE} from "../src/interfaces/IREBASE.sol";

contract TestRebaseToken is Test {
    vault private sVault;
    rebaseToken private sRebaseToken;

    address owner = makeAddr("owner");
    address user = makeAddr("user");

    function setUp() public {
        vm.startPrank(owner);
        sRebaseToken = new rebaseToken();
        sVault = new vault(IREBASE(address(sRebaseToken)));

        sRebaseToken.grantMintAndBurnRole(address(sVault));

        (bool success,) = payable(sVault).call{value: 1e18}("");
      require(!success); // for the sake of test only
        vm.stopPrank();
    }

    function test_DepositBalanceIncreaseByTimeIncrease(uint256 amount) public {
        amount = bound(amount, 1e15, type(uint96).max);
        // 1 deposit
        vm.startPrank(user);
        vm.deal(user, amount);
        sVault.deposit{value: amount}();
        // 2 check user rebase balance
        uint256 startingBalance = sRebaseToken.balanceOf(user);
        console.log("starting Balance:", startingBalance);
        assertEq(startingBalance, amount);
        // 3 warp the time and check balance
        vm.warp(block.timestamp + 1 hours);
        uint256 middleBalance = sRebaseToken.balanceOf(user);
        console.log("middle Balance:", middleBalance);
        assertGt(middleBalance, startingBalance);


        //warp the time again and check balance
        vm.warp(block.timestamp + 1 hours);
        console.log("block.timestamp", block.timestamp);
        uint endBalance = sRebaseToken.balanceOf(user);
        console.log("end balance:", endBalance);
       // assertGt(endBalance, startingBalance);
        assertGt(endBalance, middleBalance);
// its linear interest not compound interest
        vm.assertApproxEqAbs(endBalance - middleBalance, middleBalance - startingBalance, 1);


        vm.stopPrank();
    }

    function test_redeem(uint256 amount) public {
        amount = bound(amount,1e5 , type(uint96).max);
        // 1 deposit 
        vm.startPrank(user);
        vm.deal(user, amount);
        sVault.deposit{value: amount}();
        assertEq(amount, sRebaseToken.balanceOf(user) );
        vm.stopPrank();
    }
}
