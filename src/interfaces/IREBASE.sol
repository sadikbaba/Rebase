//SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IREBASE {
    function mint(
        address to,
        uint256 amount  /*, uint _interestRate */
    )
        external;
    function burn(address from, uint256 amount) external;
    function balanceOf(address _account) external view returns (uint256);
    function getUserInterestRate(address _account) external view returns (uint256);
    function getInterestRate() external view returns (uint256);
    function grantMintAndBurnRole(address _account) external;
}
