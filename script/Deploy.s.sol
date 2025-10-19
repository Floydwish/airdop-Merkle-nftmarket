// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/AirdopMerkleNFTMarket.sol";
import "../src/MyERC20Permit.sol";
import "../src/MyNFT.sol";

contract DeployScript is Script {
    bytes32 constant MERKLE_ROOT = 0xb9ac5cde92a3e6887251d664acbe25fe3cd2f44d96a3e88e5371d01e12611a4f;
    
    // Anvil 账户 1 的 Merkle Proof（白名单用户）
    bytes32[] whitelistProof;
    
    function run() external {
        // Anvil 账户 0 (部署者/卖家)
        uint256 deployerPrivateKey = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
        address deployer = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
        
        // Anvil 账户 1 (买家 - 白名单)
        uint256 buyerPrivateKey = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
        address buyer = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
        
        // 设置白名单 proof
        whitelistProof.push(0x179d68716389996cf0f34528234394cebd547c2df87e26f9387494dfafd05897);
        whitelistProof.push(0xbbc9bdc0e42f0a6d5be4aaa3bedb1d880c11fedbcc0d1342f3af8d58acca13bf);
        whitelistProof.push(0xe9707d0e6171f728f7473c24cc0432a9b07eaaf1efed6a137a4a8c12c79552d9);
        
        console.log("\n=== 1. Deploying Contracts ===");
        vm.startBroadcast(deployerPrivateKey);
        
        MyERC20Permit token = new MyERC20Permit("Test Token", "TT", 10000 ether);
        MyNFT nft = new MyNFT("Test NFT", "TNFT");
        AirdropMerkleNFTMarket market = new AirdropMerkleNFTMarket(MERKLE_ROOT);
        
        console.log("Token:  ", address(token));
        console.log("NFT:    ", address(nft));
        console.log("Market: ", address(market));
        
        vm.stopBroadcast();
        
        console.log("\n=== 2. Seller: Mint & List NFT ===");
        vm.startBroadcast(deployerPrivateKey);
        
        // Mint NFT
        uint256 tokenId = nft.mint(deployer);
        console.log("Minted NFT #", tokenId);
        
        // 授权并上架
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, 100 ether, address(token));
        console.log("Listed NFT #", tokenId, "for 100 ETH (50 ETH for whitelist)");
        
        // 给买家 mint 代币
        token.mint(buyer, 1000 ether);
        console.log("Minted 1000 tokens to buyer (test setup)");
        
        vm.stopBroadcast();
        
        console.log("\n=== 3. Buyer: Multicall (Permit + Claim) ===");
        
        // 准备 Permit 签名
        uint256 amount = 50 ether;
        uint256 deadline = block.timestamp + 1 hours;
        uint256 nonce = token.nonces(buyer);
        
        bytes32 permitHash = _getPermitHash(
            address(token),
            buyer,
            address(market),
            amount,
            nonce,
            deadline
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(buyerPrivateKey, permitHash);
        
        // 构建 Multicall
        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token), amount, deadline, v, r, s
        );
        calls[1] = abi.encodeWithSelector(
            market.claimNFT.selector,
            address(nft), tokenId, whitelistProof
        );
        
        // 执行 Multicall
        vm.startBroadcast(buyerPrivateKey);
        market.multicall(calls);
        vm.stopBroadcast();
        
        console.log("Buyer used Multicall to claim NFT");
        
        // 验证结果
        _verify(token, nft, market, deployer, buyer, tokenId);
    }
    
    function _getPermitHash(
        address tokenAddr,
        address owner,
        address spender,
        uint256 value,
        uint256 nonce,
        uint256 deadline
    ) internal view returns (bytes32) {
        bytes32 PERMIT_TYPEHASH = keccak256(
            "Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"
        );
        
        bytes32 structHash = keccak256(
            abi.encode(PERMIT_TYPEHASH, owner, spender, value, nonce, deadline)
        );
        
        bytes32 domainSeparator = MyERC20Permit(tokenAddr).DOMAIN_SEPARATOR();
        
        return keccak256(
            abi.encodePacked("\x19\x01", domainSeparator, structHash)
        );
    }
    
    function _verify(
        MyERC20Permit token,
        MyNFT nft,
        AirdropMerkleNFTMarket market,
        address deployer,
        address buyer,
        uint256 tokenId
    ) internal view {
        console.log("\n=== 4. Verification ===");
        
        // 验证 NFT 所有权
        address nftOwner = nft.ownerOf(tokenId);
        console.log("NFT owner:", nftOwner);
        console.log("Expected:  ", buyer);
        require(nftOwner == buyer, "NFT transfer failed");
        
        // 验证代币余额
        uint256 sellerBalance = token.balanceOf(deployer);
        uint256 buyerBalance = token.balanceOf(buyer);
        console.log("Seller token balance:", sellerBalance / 1 ether, "ETH");
        console.log("Buyer token balance: ", buyerBalance / 1 ether, "ETH");
        // 注意：因为使用 mint 给买家代币，所以卖家余额是 10000 + 50 = 10050
        require(sellerBalance == 10050 ether, "Seller payment failed");
        require(buyerBalance == 950 ether, "Buyer payment failed");
        
        // 验证已领取标记
        bool claimed = market.hasClaimed(buyer, address(nft), tokenId);
        console.log("Has claimed:", claimed);
        require(claimed, "Claim flag not set");
        
        console.log("\n=== Test Passed! ===");
    }
}

/*
一、测试流程：
1.部署 - Token, NFT, Market 三个合约
    给买家转代币

2.卖家操作:
    Mint NFT
    授权 NFT 给市场
    上架 NFT (价格 100 ETH)


3.买家操作:
    使用 Permit 签名
    使用 Multicall 一次性完成授权和购买
    支付 50 ETH (50% 折扣)
4.验证:
    NFT 所有权转移
    代币余额正确
    已领取标记
*/