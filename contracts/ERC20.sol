// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";

/**
 * @title BasedToken
 * @dev ERC20 token with role-based access, pausing, and burnable features
 * Use cases:
 * - Fungible tokens (utility token, governance token, etc.)
 */
contract BasedToken is ERC20, ERC20Burnable, Pausable, AccessControl {
    // Define role constants
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    mapping(address => bool) public blacklisted; // Ban certain users
    mapping(address => uint256) public lastClaim; // Track last reward claim

    constructor(uint256 initialSupply) ERC20("BasedToken", "BASED") {
        // Grant roles to the deployer
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _grantRole(PAUSER_ROLE, msg.sender);

        // Mint initial supply to deployer
        _mint(msg.sender, initialSupply);
    }

    /**
     * @dev Mint new tokens (only MINTER_ROLE can call)
     */
    function mint(address to, uint256 amount) public onlyRole(MINTER_ROLE) {
        _mint(to, amount);
    }

    /**
     * @dev Pause all transfers (only PAUSER_ROLE can call)
     */
    function pause() public onlyRole(PAUSER_ROLE) {
        _pause();
    }

    /**
     * @dev Unpause all transfers (only PAUSER_ROLE can call)
     */
    function unpause() public onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    /**
     * @dev Blacklist a user (only admin)
     */
    function setBlacklist(
        address user,
        bool status
    ) public onlyRole(DEFAULT_ADMIN_ROLE) {
        blacklisted[user] = status;
    }

    /**
     * @dev Simple daily reward claim (mint small reward to sender if 1 day has passed)
     */
    function claimReward() public {
        require(!blacklisted[msg.sender], "User blacklisted");
        require(
            block.timestamp - lastClaim[msg.sender] >= 1 days,
            "Claim once per day"
        );
        uint256 reward = 10 * (10 ** decimals()); // Define a small reward
        _mint(msg.sender, reward);
        lastClaim[msg.sender] = block.timestamp;
    }

    /**
     * @dev Hook to block transfers when paused
     */
    function _update(
        address from,
        address to,
        uint256 amount
    ) internal override {
        // TODO: Add pause check
        // super._update(from, to, amount);
        require(!paused(), "BasedToken: Token transfer paused");

        require(!blacklisted[from], "BasedToken: Sender is blacklisted");
        require(!blacklisted[to], "BasedToken: Receiver is blacklisted");

        super._update(from, to, amount);
    }
}
