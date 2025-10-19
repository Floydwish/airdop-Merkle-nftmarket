// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";


contract MyNFT is ERC721 {
    
    // 下一个要 mint 的 tokenId
    uint256 private _nextTokenId;
    
    constructor(
        string memory name,
        string memory symbol
    ) ERC721(name, symbol) {
        _nextTokenId = 1; // 从 tokenId 1 开始
    }
    
    // 铸造新的 NFT
    function mint(address to) external returns (uint256) {
        uint256 tokenId = _nextTokenId++;
        _mint(to, tokenId);
        return tokenId;
    }
    
    // 批量 mint NFT（方便测试）
    function batchMint(address to, uint256 amount) external returns (uint256 startTokenId) {
        startTokenId = _nextTokenId;
        for (uint256 i = 0; i < amount; i++) {
            _mint(to, _nextTokenId++);
        }
    }
    
    // 查询下一个 tokenId
    function nextTokenId() external view returns (uint256) {
        return _nextTokenId;
    }
}

