// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";

contract AirdropMerkleNFTMarket {

    // ============ 状态变量 ============
    
    // Merkle 树根，用于验证白名单 (不可更改)
    bytes32 public immutable merkleRoot;
    
    // NFT 上架信息结构体
    struct Listing {
        address seller;        // 卖家地址
        uint256 price;         // 原价（白名单用户支付 50%）
        address paymentToken;  // 支付代币地址
        bool active;           // 是否有效
    }

        // NFT 上架映射：NFT 合约地址 => tokenId => 上架信息
    mapping(address => mapping(uint256 => Listing)) public listings;
    
    // 白名单用户已领取记录：用户地址 => NFT 合约 => tokenId => 是否已领取
    mapping(address => mapping(address => mapping(uint256 => bool))) public claimed;

    // ============ 事件 ============

    // NFT 上架
    event NFTListed(
        address indexed nftAddress,
        uint256 indexed tokenId,
        address indexed seller,
        uint256 price,
        address paymentToken
    );
    
    // NFT 领取
    event NFTClaimed(
        address indexed buyer,
        address indexed nftAddress,
        uint256 indexed tokenId,
        uint256 paidPrice
    );
    
    // NFT 下架
    event NFTDelisted(
        address indexed nftAddress,
        uint256 indexed tokenId
    );

    // _merkleRoot: Merkle 树根
    constructor(bytes32 _merkleRoot) {
        merkleRoot = _merkleRoot;
    }


    // 上架 NFT 
    function listNFT(
        address nftAddress,
        uint256 tokenId,
        uint256 price,        // 原价（白名单 50% 价格）
        address paymentToken  // 支付代币
    ) external {
        // 检查 NFT 合约地址是否有效
        require(nftAddress != address(0), "Invalid NFT address");

        // 检查 token 合约地址是否有效
        require(paymentToken != address(0), "Invalid token address");

        // 检查价格
        require(price > 0, "Price must be greater than 0");
        

        IERC721 nft = IERC721(nftAddress);
        
        // 验证所有权
        require(nft.ownerOf(tokenId) == msg.sender, "Not NFT owner");
        
        // 验证未上架
        require(!listings[nftAddress][tokenId].active, "Already listed");
        
        // 验证授权
        require(
            nft.getApproved(tokenId) == address(this) || 
            nft.isApprovedForAll(msg.sender, address(this)),
            "NFT not approved"
        );
        
        // 转移 NFT 到合约
        nft.transferFrom(msg.sender, address(this), tokenId);
        
        // 保存上架信息
        listings[nftAddress][tokenId] = Listing({
            seller: msg.sender,
            price: price,
            paymentToken: paymentToken,
            active: true
        });
        
        // 上架事件
        emit NFTListed(nftAddress, tokenId, msg.sender, price, paymentToken);
    }

    // 调用 ERC20 的 permit 进行授权
    // 供 multicall 调用
    function permitPrePay(
        address token,
        uint256 amount,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external {
        IERC20Permit(token).permit(
            msg.sender,
            address(this),
            amount,
            deadline,
            v,
            r,
            s
        );
    }

    // 白名单用户领取 NFT (50% 价格)
    function claimNFT(
        address nftAddress,
        uint256 tokenId,
        bytes32[] calldata merkleProof  // Merkle 证明
    ) external {
        // 验证上架状态
        Listing memory listing = listings[nftAddress][tokenId];
        require(listing.active, "NFT not listed");
        
        // 验证未领取
        require(!claimed[msg.sender][nftAddress][tokenId], "Already claimed");
        
        // 验证白名单
        bytes32 leaf = keccak256(abi.encodePacked(msg.sender));
        require( // merkleRoot: 构造时传入
            MerkleProof.verify(merkleProof, merkleRoot, leaf),
            "Not in whitelist"
        );
        
        // 计算折扣价格（50% off）
        uint256 discountPrice;
        unchecked {
            discountPrice = listing.price / 2; // 优化？
        }
        
        // 标记已领取
        claimed[msg.sender][nftAddress][tokenId] = true;
        
        // 删除上架信息
        delete listings[nftAddress][tokenId];
        
        // 转账代币给卖家
        IERC20(listing.paymentToken).transferFrom(
            msg.sender,
            listing.seller,
            discountPrice
        );
        
        // 转移 NFT 给买家
        IERC721(nftAddress).transferFrom(address(this), msg.sender, tokenId);
        
        // NFT 领取事件
        emit NFTClaimed(msg.sender, nftAddress, tokenId, discountPrice);
    }


    // 批量调用：delegatecall
    // 此处用于：调用 permitPrePay + claimNFT
    // data: 函数数组
    function multicall(bytes[] calldata data) external returns (bytes[] memory results) {
        results = new bytes[](data.length);
        
        // 根据传入函数个数顺序执行
        for (uint256 i = 0; i < data.length; i++) {
            // delegatecall 调用
            (bool success, bytes memory result) = address(this).delegatecall(data[i]);
            require(success, "Multicall: call failed");
            
            // 返回结果数组
            results[i] = result; 
        }
    }

    // 卖家取消上架的 NFT
    function delistNFT(address nftAddress, uint256 tokenId) external {
        Listing memory listing = listings[nftAddress][tokenId];
        require(listing.active, "NFT not listed");

        // 仅限卖家
        require(listing.seller == msg.sender, "Not seller");
        
        // 删除上架信息
        delete listings[nftAddress][tokenId];
        
        // 退还 NFT
        IERC721(nftAddress).transferFrom(address(this), msg.sender, tokenId);
        
        // 取消上架事件
        emit NFTDelisted(nftAddress, tokenId);
    }

    // 查询上架的 NFT 信息
    function getListing(address nftAddress, uint256 tokenId) 
        external 
        view 
        returns (Listing memory) 
    {
        return listings[nftAddress][tokenId];
    }

    // 查询白名单用户是否已领取 NFT
    function hasClaimed(address user, address nftAddress, uint256 tokenId) 
        external 
        view 
        returns (bool) 
    {
        return claimed[user][nftAddress][tokenId];
    }

}