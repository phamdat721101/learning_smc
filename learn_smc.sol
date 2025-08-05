// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/// @title PayToLearn: pay-to-unlock custom investment strategies
/// @notice Users select a style, purchase packages via ETH, and retrieve their strategy content.
contract PayToLearn is Ownable, ReentrancyGuard {
    enum Style { Conservative, Balanced, Aggressive }

    struct Package {
        uint256 id;
        uint256 priceWei;
        string name;
        string ipfsHash; // off-chain reference
        bool exists;
    }

    // packageId => Package
    mapping(uint256 => Package) public packages;
    uint256[] public packageIds;

    // user address => selected Style
    mapping(address => Style) public userStyle;
    // user address => packageId => purchased?
    mapping(address => mapping(uint256 => bool)) public hasPurchased;
    // user address => list of purchased package IDs
    mapping(address => uint256[]) private userPurchases;

    event PackageCreated(uint256 indexed packageId, string name, uint256 priceWei, string ipfsHash);
    event PackageUpdated(uint256 indexed packageId, uint256 priceWei, string ipfsHash);
    event PackageDeleted(uint256 indexed packageId);
    event StyleSelected(address indexed user, Style style);
    event PackagePurchased(address indexed user, uint256 indexed packageId, uint256 priceWei);

    /// @dev Pass initial owner to Ownable as required by OZ >=4.9
    constructor(address initialOwner) Ownable(initialOwner) {}

    /// @notice Create a new investment package
    function createPackage(
        uint256 _id,
        string calldata _name,
        uint256 _priceWei,
        string calldata _ipfsHash
    ) external onlyOwner {
        require(!packages[_id].exists, "Package ID exists");
        packages[_id] = Package(_id, _priceWei, _name, _ipfsHash, true);
        packageIds.push(_id);
        emit PackageCreated(_id, _name, _priceWei, _ipfsHash);
    }

    /// @notice Update price or content of an existing package
    function updatePackage(
        uint256 _id,
        uint256 _newPriceWei,
        string calldata _newIpfsHash
    ) external onlyOwner {
        require(packages[_id].exists, "Not found");
        packages[_id].priceWei = _newPriceWei;
        packages[_id].ipfsHash = _newIpfsHash;
        emit PackageUpdated(_id, _newPriceWei, _newIpfsHash);
    }

    /// @notice Delete a package
    function deletePackage(uint256 _id) external onlyOwner {
        require(packages[_id].exists, "Not found");
        delete packages[_id];
        // remove ID from array efficiently
        for (uint i = 0; i < packageIds.length; i++) {
            if (packageIds[i] == _id) {
                packageIds[i] = packageIds[packageIds.length - 1];
                packageIds.pop();
                break;
            }
        }
        emit PackageDeleted(_id);
    }

    /// @notice User selects their investment style
    function selectStyle(Style _style) external {
        userStyle[msg.sender] = _style;
        emit StyleSelected(msg.sender, _style);
    }

    /// @notice Purchase a package; style must be selected first
    function purchasePackage(uint256 _id) external payable nonReentrant {
        Package memory pkg = packages[_id];
        require(pkg.exists, "Not found");
        require(msg.value == pkg.priceWei, "Wrong amount");
        require(!hasPurchased[msg.sender][_id], "Already purchased");
        require(
            uint8(userStyle[msg.sender]) <= uint8(Style.Aggressive),
            "Select style first"
        );
        hasPurchased[msg.sender][_id] = true;
        userPurchases[msg.sender].push(_id);
        emit PackagePurchased(msg.sender, _id, msg.value);
    }

    /// @notice Retrieve purchased package IDs for a user
    function getPurchasedPackages(address _user) external view returns (uint256[] memory) {
        return userPurchases[_user];
    }

    /// @notice Withdraw accumulated ETH to specified address
    function withdraw(address payable _to) external onlyOwner {
        uint256 balance = address(this).balance;
        require(balance > 0, "No funds");
        _to.transfer(balance);
    }

    /// @notice Get all package IDs
    function getAvailablePackages() external view returns (uint256[] memory) {
        return packageIds;
    }
}
