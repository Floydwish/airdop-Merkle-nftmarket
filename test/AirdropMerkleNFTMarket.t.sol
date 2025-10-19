// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/AirdopMerkleNFTMarket.sol";
import "../src/MyERC20Permit.sol";
import "../src/MyNFT.sol";

contract AirdropMerkleNFTMarketTest is Test {
    
    // ============ 合约实例 ============
    AirdropMerkleNFTMarket public market;
    MyERC20Permit public token;
    MyNFT public nft;
    
    // ============ 测试账户 ============
    // Anvil 默认账户（与 generateMerkleTree.ts 中的白名单一致）
    address public seller = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;      // 账户 0 - 白名单
    address public whitelistBuyer = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8; // 账户 1 - 白名单
    address public whitelistBuyer2 = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC; // 账户 2 - 白名单
    address public nonWhitelistBuyer = address(0x9999); // 非白名单用户
    
    // ============ Merkle 数据 ============
    // 从 merkle/root.json 获取
    bytes32 public constant MERKLE_ROOT = 0xb9ac5cde92a3e6887251d664acbe25fe3cd2f44d96a3e88e5371d01e12611a4f;
    
    // Merkle Proofs（从 merkle/whitelist.json 获取）
    bytes32[] public sellerProof;
    bytes32[] public whitelistBuyerProof;
    bytes32[] public whitelistBuyer2Proof;
    
    // ============ 测试常量 ============
    uint256 public constant NFT_PRICE = 100 ether;
    uint256 public constant INITIAL_TOKEN_SUPPLY = 10000 ether;
    
    // ============ 私钥（用于 permit 签名）============
    uint256 public constant SELLER_PRIVATE_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    uint256 public constant WHITELIST_BUYER_PRIVATE_KEY = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
    
    function setUp() public {
        // 1. 设置 Merkle Proofs
        _setupMerkleProofs();
        
        // 2. 部署合约
        token = new MyERC20Permit("Test Token", "TT", INITIAL_TOKEN_SUPPLY);
        nft = new MyNFT("Test NFT", "TNFT");
        market = new AirdropMerkleNFTMarket(MERKLE_ROOT);
        
        // 3. 为卖家 mint NFT
        vm.prank(seller);
        nft.mint(seller);
        
        // 4. 为买家分配代币
        token.transfer(whitelistBuyer, 1000 ether);
        token.transfer(whitelistBuyer2, 1000 ether);
        token.transfer(nonWhitelistBuyer, 1000 ether);
        
        // 5. 标记测试账户（用于更好的日志输出）
        vm.label(seller, "Seller");
        vm.label(whitelistBuyer, "WhitelistBuyer");
        vm.label(whitelistBuyer2, "WhitelistBuyer2");
        vm.label(nonWhitelistBuyer, "NonWhitelistBuyer");
        vm.label(address(market), "Market");
        vm.label(address(token), "Token");
        vm.label(address(nft), "NFT");
    }
    
    // 设置 Merkle Proofs
    function _setupMerkleProofs() internal {
        // Seller proof (账户 0)
        sellerProof.push(0x63751f7e0dd6b53cdb953439f5aefcaf063b5d49a61153ef83bb267330f3e8b7);
        
        // WhitelistBuyer proof (账户 1)
        whitelistBuyerProof.push(0x179d68716389996cf0f34528234394cebd547c2df87e26f9387494dfafd05897);
        whitelistBuyerProof.push(0xbbc9bdc0e42f0a6d5be4aaa3bedb1d880c11fedbcc0d1342f3af8d58acca13bf);
        whitelistBuyerProof.push(0xe9707d0e6171f728f7473c24cc0432a9b07eaaf1efed6a137a4a8c12c79552d9);
        
        // WhitelistBuyer2 proof (账户 2)
        whitelistBuyer2Proof.push(0x3f381cc1808abb2292e928412f7b2e091e5903d17e77971d71d01aa4b747323d);
        whitelistBuyer2Proof.push(0xda6abb198259c8ed5c6fe411f39946b76de44e6e858bcc507d6bb94ec725107f);
        whitelistBuyer2Proof.push(0xe9707d0e6171f728f7473c24cc0432a9b07eaaf1efed6a137a4a8c12c79552d9);
    }
    
    // ============ 基础测试 ============
    
    // 测试 1: 合约部署
    function test_Deployment() public view {
        assertEq(market.merkleRoot(), MERKLE_ROOT, "Merkle root mismatch");
        assertEq(token.totalSupply(), INITIAL_TOKEN_SUPPLY, "Token supply mismatch");
        assertEq(nft.ownerOf(1), seller, "NFT owner mismatch");
    }
    
    // 测试 2: NFT 上架成功
    function test_ListNFT_Success() public {
        uint256 tokenId = 1;
        
        vm.startPrank(seller);
        
        // 授权 NFT 给市场合约
        nft.approve(address(market), tokenId);
        
        // 上架 NFT
        vm.expectEmit(true, true, true, true);
        emit AirdropMerkleNFTMarket.NFTListed(
            address(nft),
            tokenId,
            seller,
            NFT_PRICE,
            address(token)
        );
        
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        
        vm.stopPrank();
        
        // 验证上架信息
        AirdropMerkleNFTMarket.Listing memory listing = market.getListing(address(nft), tokenId);
        assertEq(listing.seller, seller, "Seller mismatch");
        assertEq(listing.price, NFT_PRICE, "Price mismatch");
        assertEq(listing.paymentToken, address(token), "Token mismatch");
        assertTrue(listing.active, "Listing should be active");
        
        // 验证 NFT 已转移到市场合约
        assertEq(nft.ownerOf(tokenId), address(market), "NFT should be in market");
    }
    
    // 测试 3: NFT 上架失败 - 未授权
    function test_ListNFT_Fail_NotApproved() public {
        uint256 tokenId = 1;
        
        vm.startPrank(seller);
        
        // 不授权，直接上架
        vm.expectRevert("NFT not approved");
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        
        vm.stopPrank();
    }
    
    // 测试 4: NFT 上架失败 - 非所有者
    function test_ListNFT_Fail_NotOwner() public {
        uint256 tokenId = 1;
        
        vm.startPrank(whitelistBuyer);
        
        vm.expectRevert("Not NFT owner");
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        
        vm.stopPrank();
    }
    
    // 测试 5: NFT 上架失败 - 价格为 0
    function test_ListNFT_Fail_ZeroPrice() public {
        uint256 tokenId = 1;
        
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        
        vm.expectRevert("Price must be greater than 0");
        market.listNFT(address(nft), tokenId, 0, address(token));
        
        vm.stopPrank();
    }
    
    // 测试 6: 白名单用户购买 NFT（传统方式：先 approve 再 claimNFT）
    function test_ClaimNFT_Whitelist_WithApprove() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2; // 50% 折扣
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 记录初始余额
        uint256 sellerBalanceBefore = token.balanceOf(seller);
        uint256 buyerBalanceBefore = token.balanceOf(whitelistBuyer);
        
        // 买家购买
        vm.startPrank(whitelistBuyer);
        
        // 授权代币
        token.approve(address(market), discountPrice);
        
        // 领取 NFT
        vm.expectEmit(true, true, true, true);
        emit AirdropMerkleNFTMarket.NFTClaimed(
            whitelistBuyer,
            address(nft),
            tokenId,
            discountPrice
        );
        
        market.claimNFT(address(nft), tokenId, whitelistBuyerProof);
        
        vm.stopPrank();
        
        // 验证结果
        assertEq(nft.ownerOf(tokenId), whitelistBuyer, "Buyer should own NFT");
        assertEq(
            token.balanceOf(seller),
            sellerBalanceBefore + discountPrice,
            "Seller should receive payment"
        );
        assertEq(
            token.balanceOf(whitelistBuyer),
            buyerBalanceBefore - discountPrice,
            "Buyer should pay discount price"
        );
        
        // 验证上架信息已删除
        AirdropMerkleNFTMarket.Listing memory listing = market.getListing(address(nft), tokenId);
        assertFalse(listing.active, "Listing should be inactive");
        
        // 验证已领取标记
        assertTrue(
            market.hasClaimed(whitelistBuyer, address(nft), tokenId),
            "Should be marked as claimed"
        );
    }
    
    // 测试 7: 非白名单用户购买失败
    function test_ClaimNFT_Fail_NotInWhitelist() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 非白名单用户尝试购买
        vm.startPrank(nonWhitelistBuyer);
        token.approve(address(market), discountPrice);
        
        // 使用空 proof（或错误 proof）
        bytes32[] memory emptyProof = new bytes32[](0);
        
        vm.expectRevert("Not in whitelist");
        market.claimNFT(address(nft), tokenId, emptyProof);
        
        vm.stopPrank();
    }
    
    // 测试 8: 重复领取失败
    function test_ClaimNFT_Fail_AlreadyClaimed() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 第一次购买成功
        vm.startPrank(whitelistBuyer);
        token.approve(address(market), discountPrice);
        market.claimNFT(address(nft), tokenId, whitelistBuyerProof);
        vm.stopPrank();
        
        // 卖家再次上架同一个 NFT
        vm.startPrank(whitelistBuyer);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 同一用户尝试再次领取
        vm.startPrank(whitelistBuyer);
        token.approve(address(market), discountPrice);
        
        vm.expectRevert("Already claimed");
        market.claimNFT(address(nft), tokenId, whitelistBuyerProof);
        
        vm.stopPrank();
    }
    
    // 测试 9: 卖家取消上架
    function test_DelistNFT_Success() public {
        uint256 tokenId = 1;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        
        // 取消上架
        vm.expectEmit(true, true, false, false);
        emit AirdropMerkleNFTMarket.NFTDelisted(address(nft), tokenId);
        
        market.delistNFT(address(nft), tokenId);
        vm.stopPrank();
        
        // 验证 NFT 已退还
        assertEq(nft.ownerOf(tokenId), seller, "NFT should be returned to seller");
        
        // 验证上架信息已删除
        AirdropMerkleNFTMarket.Listing memory listing = market.getListing(address(nft), tokenId);
        assertFalse(listing.active, "Listing should be inactive");
    }
    
    // 测试 10: 非卖家无法取消上架
    function test_DelistNFT_Fail_NotSeller() public {
        uint256 tokenId = 1;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 其他用户尝试取消上架
        vm.startPrank(whitelistBuyer);
        
        vm.expectRevert("Not seller");
        market.delistNFT(address(nft), tokenId);
        
        vm.stopPrank();
    }
    
    // ============ Multicall 测试 ============
    
    // 测试 11: 使用 Multicall 一次性完成 Permit + ClaimNFT
    function test_Multicall_PermitAndClaim_Success() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 记录初始余额
        uint256 sellerBalanceBefore = token.balanceOf(seller);
        uint256 buyerBalanceBefore = token.balanceOf(whitelistBuyer);
        
        // 准备 permit 签名
        uint256 deadline = block.timestamp + 1 hours;
        
        // 构建 permit 签名数据
        bytes32 permitHash = _getPermitHash(
            whitelistBuyer,
            address(market),
            discountPrice,
            token.nonces(whitelistBuyer),
            deadline
        );
        
        // 使用私钥签名
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(WHITELIST_BUYER_PRIVATE_KEY, permitHash);
        
        // 准备 multicall 数据
        bytes[] memory calls = new bytes[](2);
        
        // 调用 1: permitPrePay
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token),
            discountPrice,
            deadline,
            v,
            r,
            s
        );
        
        // 调用 2: claimNFT
        calls[1] = abi.encodeWithSelector(
            market.claimNFT.selector,
            address(nft),
            tokenId,
            whitelistBuyerProof
        );
        
        // 执行 multicall
        vm.prank(whitelistBuyer);
        market.multicall(calls);
        
        // 验证结果
        assertEq(nft.ownerOf(tokenId), whitelistBuyer, "Buyer should own NFT");
        assertEq(
            token.balanceOf(seller),
            sellerBalanceBefore + discountPrice,
            "Seller should receive payment"
        );
        assertEq(
            token.balanceOf(whitelistBuyer),
            buyerBalanceBefore - discountPrice,
            "Buyer should pay discount price"
        );
        assertTrue(
            market.hasClaimed(whitelistBuyer, address(nft), tokenId),
            "Should be marked as claimed"
        );
    }
    
    // 测试 12: 不同买家使用 Multicall
    function test_Multicall_DifferentBuyer_Success() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 使用 whitelistBuyer2（账户 2）
        uint256 buyer2PrivateKey = 0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a;
        
        uint256 deadline = block.timestamp + 1 hours;
        
        bytes32 permitHash = _getPermitHash(
            whitelistBuyer2,
            address(market),
            discountPrice,
            token.nonces(whitelistBuyer2),
            deadline
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(buyer2PrivateKey, permitHash);
        
        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token),
            discountPrice,
            deadline,
            v,
            r,
            s
        );
        calls[1] = abi.encodeWithSelector(
            market.claimNFT.selector,
            address(nft),
            tokenId,
            whitelistBuyer2Proof
        );
        
        // 执行
        vm.prank(whitelistBuyer2);
        market.multicall(calls);
        
        // 验证
        assertEq(nft.ownerOf(tokenId), whitelistBuyer2, "Buyer2 should own NFT");
        assertTrue(
            market.hasClaimed(whitelistBuyer2, address(nft), tokenId),
            "Should be marked as claimed"
        );
    }
    
    // 测试 13: Multicall 仅调用 permitPrePay（不购买）
    function test_Multicall_OnlyPermit() public {
        uint256 discountPrice = NFT_PRICE / 2;
        uint256 deadline = block.timestamp + 1 hours;
        
        bytes32 permitHash = _getPermitHash(
            whitelistBuyer,
            address(market),
            discountPrice,
            token.nonces(whitelistBuyer),
            deadline
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(WHITELIST_BUYER_PRIVATE_KEY, permitHash);
        
        // 只调用 permitPrePay
        bytes[] memory calls = new bytes[](1);
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token),
            discountPrice,
            deadline,
            v,
            r,
            s
        );
        
        vm.prank(whitelistBuyer);
        market.multicall(calls);
        
        // 验证授权成功
        assertEq(
            token.allowance(whitelistBuyer, address(market)),
            discountPrice,
            "Allowance should be set"
        );
    }
    
    // 测试 14: Multicall 使用无效签名失败
    function test_Multicall_InvalidSignature_Fail() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        uint256 deadline = block.timestamp + 1 hours;
        
        // 使用错误的私钥签名
        uint256 wrongPrivateKey = 0x1234567890abcdef;
        
        bytes32 permitHash = _getPermitHash(
            whitelistBuyer,
            address(market),
            discountPrice,
            token.nonces(whitelistBuyer),
            deadline
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(wrongPrivateKey, permitHash);
        
        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token),
            discountPrice,
            deadline,
            v,
            r,
            s
        );
        calls[1] = abi.encodeWithSelector(
            market.claimNFT.selector,
            address(nft),
            tokenId,
            whitelistBuyerProof
        );
        
        // 应该失败
        vm.prank(whitelistBuyer);
        vm.expectRevert(); // Permit 会因为签名无效而失败
        market.multicall(calls);
    }
    
    // 测试 15: Multicall 过期的 deadline
    function test_Multicall_ExpiredDeadline_Fail() public {
        uint256 tokenId = 1;
        uint256 discountPrice = NFT_PRICE / 2;
        
        // 卖家上架 NFT
        vm.startPrank(seller);
        nft.approve(address(market), tokenId);
        market.listNFT(address(nft), tokenId, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 使用已过期的 deadline
        uint256 deadline = block.timestamp - 1;
        
        bytes32 permitHash = _getPermitHash(
            whitelistBuyer,
            address(market),
            discountPrice,
            token.nonces(whitelistBuyer),
            deadline
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(WHITELIST_BUYER_PRIVATE_KEY, permitHash);
        
        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token),
            discountPrice,
            deadline,
            v,
            r,
            s
        );
        calls[1] = abi.encodeWithSelector(
            market.claimNFT.selector,
            address(nft),
            tokenId,
            whitelistBuyerProof
        );
        
        vm.prank(whitelistBuyer);
        vm.expectRevert(); // Permit 会因为 deadline 过期而失败
        market.multicall(calls);
    }
    
    // 测试 16: Multicall 批量操作（3 个调用）
    function test_Multicall_MultipleOperations() public {
        // Mint 更多 NFT
        vm.startPrank(seller);
        nft.mint(seller); // tokenId 2
        nft.mint(seller); // tokenId 3
        vm.stopPrank();
        
        uint256 discountPrice = NFT_PRICE / 2;
        uint256 deadline = block.timestamp + 1 hours;
        
        bytes32 permitHash = _getPermitHash(
            whitelistBuyer,
            address(market),
            discountPrice * 2, // 授权购买 2 个 NFT 的金额
            token.nonces(whitelistBuyer),
            deadline
        );
        
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(WHITELIST_BUYER_PRIVATE_KEY, permitHash);
        
        // 上架 NFT 1
        vm.startPrank(seller);
        nft.approve(address(market), 1);
        market.listNFT(address(nft), 1, NFT_PRICE, address(token));
        vm.stopPrank();
        
        // 准备 3 个调用：permit + claim NFT 1 + (后续可以再 claim 其他)
        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeWithSelector(
            market.permitPrePay.selector,
            address(token),
            discountPrice * 2,
            deadline,
            v,
            r,
            s
        );
        calls[1] = abi.encodeWithSelector(
            market.claimNFT.selector,
            address(nft),
            1,
            whitelistBuyerProof
        );
        
        vm.prank(whitelistBuyer);
        market.multicall(calls);
        
        // 验证第一个 NFT 已购买
        assertEq(nft.ownerOf(1), whitelistBuyer, "Should own NFT 1");
        
        // 验证还有剩余授权额度
        assertEq(
            token.allowance(whitelistBuyer, address(market)),
            discountPrice, // 还剩一个 NFT 的金额
            "Should have remaining allowance"
        );
    }
    
    // ============ 辅助函数 ============
    
    /**
     * @notice 生成 EIP-2612 Permit 签名哈希
     */
    function _getPermitHash(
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
        
        bytes32 domainSeparator = token.DOMAIN_SEPARATOR();
        
        return keccak256(
            abi.encodePacked("\x19\x01", domainSeparator, structHash)
        );
    }
}

