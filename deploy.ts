import { ethers } from "hardhat";

async function main() {
  const feed = process.env.BSC_TESTNET_PRICE_FEED;
  if (!feed || !ethers.isAddress(feed)) {
    throw new Error("Set BSC_TESTNET_PRICE_FEED to a verified BNB/USD oracle address.");
  }
  const Factory = await ethers.getContractFactory("NameProtocol");
  const contract = await Factory.deploy(feed);
  await contract.waitForDeployment();
  console.log("NameProtocol deployed:", await contract.getAddress());
  console.log("Oracle feed:", feed);
  console.log("Verify the address and run tests before any mainnet deployment.");
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
