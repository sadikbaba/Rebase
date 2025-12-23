//SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {rebaseToken} from "../src/rebaseToken.sol";
import {vault} from "../src/vault.sol";
import {IREBASE} from "../src/interfaces/IREBASE.sol";

contract TestRebaseToken is Test {
    vault private sVault;
    rebaseToken private sRebaseToken;

    address owner = makeAddr("owner");
    address user = makeAddr("user");

    function addRewardsToVault(uint256 amount) public {
        (bool success,) = payable(address(sVault)).call{value: amount}("");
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
        uint256 correctAmount = 1e18;
        uint256 invalidAmount = 2e18;

        vm.startPrank(user);
        vm.deal(user, correctAmount);
        sVault.deposit{value: correctAmount}();
        assertEq(sRebaseToken.balanceOf(user), correctAmount);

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

        assertEq(balance, etherBalance);
        assertGt(balance, depositAmount);
    }
    /**
     *
     * @param amount means deposit amount
     * @param amountToSend means sending amount
     */

    function testTransfer(uint256 amount, uint256 amountToSend) public {
        amount = bound(amount, 1e18, 2e18);
        amountToSend = bound(amountToSend, 1e15, 1e17); // sending amount will be lessThan deposited amount always.
        // 1 deposit
        vm.deal(user, amount);
        vm.prank(user);
        sVault.deposit{value: amount}();

        // address recipient
        address user2 = makeAddr("user2");
        uint256 userBalance = sRebaseToken.balanceOf(user);
        uint256 user2Balance = sRebaseToken.balanceOf(user2);
        assertEq(userBalance, amount);
        assertEq(user2Balance, 0); // user 2 has no balance

        // owner reduce Interest , in this contract interest will only decrease
        vm.prank(owner);
        sRebaseToken.setInterestRate(4e10);

        // 2 Transfer

        vm.prank(user);
        sRebaseToken.transfer(user2, amountToSend);

        uint256 userBalanceAfterTransfer = sRebaseToken.balanceOf(user);
        uint256 user2BalanceAfterTransfer = sRebaseToken.balanceOf(user2);

        assertEq(userBalanceAfterTransfer, userBalance - amountToSend);
        assertEq(user2BalanceAfterTransfer, amountToSend);

        // users interest rate, we are not making new deposit so user2 will inheritance user interest

        assertEq(sRebaseToken.getUserInterestRate(user), 5e10);
        assertEq(sRebaseToken.getUserInterestRate(user2), 5e10);
        assertEq(sRebaseToken.getUserInterestRate(user), sRebaseToken.getUserInterestRate(user2));
    }

    function test_cannotSetInterestRate(uint256 newInterestRate) public {
        vm.prank(user);
        vm.expectRevert();
        sRebaseToken.setInterestRate(newInterestRate);
    }

    function test_cannotMintAndBurn() public {
        vm.prank(user);
        vm.expectRevert();
        sRebaseToken.mint(user, 100);
        vm.expectRevert();
        sRebaseToken.burn(user, 100);
    }

    function test_getPrincipleAmount(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        vm.prank(user);
        vm.deal(user, amount);
        sVault.deposit{value: amount}();
        assertEq(sRebaseToken.principalBalanceOf(user), amount);

        vm.warp(block.timestamp + 1 hours);
        assertEq(sRebaseToken.principalBalanceOf(user), amount);
    }

    function test_getRebaseAddress() public view {
        assertEq(sVault.getRebaseToken(), address(sRebaseToken));
    }

    function test_setInterestRateOnlyDecrease(uint256 newInterestRate) public {
        uint256 initialInterestRate = sRebaseToken.getInterestRate();
        newInterestRate = bound(newInterestRate, initialInterestRate, type(uint96).max);
        vm.prank(owner);
        vm.expectRevert();
        sRebaseToken.setInterestRate(newInterestRate);
        assertEq(sRebaseToken.getInterestRate(), initialInterestRate);
    }

    function testTransferIfAAmountIsTypeUint256() public {
        uint256 amount = type(uint256).max;
        vm.prank(user);
        vm.deal(user, amount);
        // deposit
        sVault.deposit{value: amount}();

        // Recipient address

        address user2 = makeAddr("user2");

        // 2 Transfer

        sRebaseToken.transfer(user2, amount);
    }

    function testTransferFrom(uint256 amount, uint256 amountToSend) public {
        amount = bound(amount, 1e6, type(uint96).max);
        amountToSend = bound(amountToSend, 1e4, 1e5);

        vm.deal(user, amount);
        vm.startPrank(user);
        // recipient
        address user2 = makeAddr("user");
        // 1 deposit
        sVault.deposit{value: amount}();
        //approve user 2 to make transferFrom
        sRebaseToken.approve(user2, amountToSend);
        vm.stopPrank();

        // 2 Transfer
        // user2 making Transfer
        vm.startPrank(user2);
        sRebaseToken.transferFrom(user, user2, amountToSend);
        vm.stopPrank();
    }

    function test_redeemFailed() public {
        uint256 amount = 1e18;
        uint256 invalidAmount = 2e18;
        // 1 deposit
        vm.startPrank(user);
        vm.deal(user, amount);
        sVault.deposit{value: amount}();
        assertEq(amount, sRebaseToken.balanceOf(user));
        // Redeem
        vm.expectRevert();
        sVault.redeem(invalidAmount);

        vm.stopPrank();
    }
}
