const { ethers, upgrades } = require("hardhat")

async function main() {
  const [deployer] = await ethers.getSigners()
  console.log("deployer: ", deployer.address)

  // 部署TestERC721合约
  let TestERC721 = await ethers.getContractFactory("TestERC721")
  const testERC721 = await TestERC721.deploy()
  await testERC721.deployed()
  console.log("testERC721 contract deployed to:", testERC721.address)

  // mint 一些NFT用于测试
  tx = await testERC721.mint(deployer.address, 0);
  await tx.wait()
  tx = await testERC721.mint(deployer.address, 1);
  await tx.wait()
  tx = await testERC721.mint(deployer.address, 2);
  await tx.wait()
  console.log("mint 3 NFTs successfully")
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error)
    process.exit(1)
  })
