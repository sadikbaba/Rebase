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

    function addRewardsToVault(uint amount) public {
      (bool success , ) =  payable(address(sVault)).call{value: amount}("");
      require(success);
    }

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
        uint256 endBalance = sRebaseToken.balanceOf(user);
        console.log("end balance:", endBalance);
        // assertGt(endBalance, startingBalance);
        assertGt(endBalance, middleBalance);
        // its linear interest not compound interest
        vm.assertApproxEqAbs(endBalance - middleBalance, middleBalance - startingBalance, 1);

        vm.stopPrank();
    }

    function test_redeem(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        // 1 deposit
        vm.startPrank(user);
        vm.deal(user, amount);
        sVault.deposit{value: amount}();
        assertEq(amount, sRebaseToken.balanceOf(user));
        // Redeem

        sVault.redeem(type(uint256).max);
        assertEq(sRebaseToken.balanceOf(user), 0);
        assertEq(address(user).balance, amount);
        vm.stopPrank();
    }


    function testTryRedeemOverAmount() public {
        // try to deposit 1 ether and redeem 2 ether
      uint256 CorrectAmount = 1e18; 
      uint256 invalidAmount = 2e18;

      vm.startPrank(user);
      vm.deal(user, CorrectAmount);
      sVault.deposit{value: CorrectAmount}();
      assertEq(sRebaseToken.balanceOf(user), CorrectAmount);

      // Redeeming > what we deposited
      vm.expectRevert();
      sVault.redeem(invalidAmount);
      vm.stopPrank();
    }


    function testRedeemAfterTimePassed(uint256 depositAmount, uint256 time) public {
       time = bound(time, 1000, type(uint96).max);
       depositAmount = bound(depositAmount, 1e5, type(uint96).max);

       //Deposit funds
       vm.deal(user, depositAmount);
       vm.prank(user);
       sVault.deposit{value: depositAmount}();

       //check balance has increase After time passed
       vm.warp(block.timestamp + 1 hours);

       //Get balance after time has Passed
       uint256 balance = sRebaseToken.balanceOf(user);


       // Add reward to the vault 
       vm.deal(owner, balance - depositAmount); 
       vm.prank(owner);
       addRewardsToVault(balance - depositAmount);


       // Redeem funds 
       vm.prank(user);
       sVault.redeem(balance);

       uint256 etherBalance = address(user).balance;


       assertEq(balance , etherBalance);
       assertGt(balance, depositAmount);

    }
    /**
     * 
     * @param amount means deposit amount
     * @param amountToSend 
     */

    function testTransfer(uint amount, uint amountToSend) public {
        amount = bound(amount 1e18, 2e18);
        amountToSend = bound(amountToSend, 1e15, 1e17);// sending amount will be lessThan deposited amount always.
      //deposit
        vm.deal(user, amount);
        vm.prank(user);
        sVault.deposit{value: amount}();

    }
 

}
