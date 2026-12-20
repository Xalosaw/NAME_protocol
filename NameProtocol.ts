import { expect } from "chai";
import { ethers } from "hardhat";

describe("NameProtocol", function () {
  async function deploy() {
    const [owner, alice, bob, carol] = await ethers.getSigners();
    const Feed = await ethers.getContractFactory("MockPriceFeed");
    const feed = await Feed.deploy();
    const Name = await ethers.getContractFactory("NameProtocol");
    const protocol = await Name.deploy(await feed.getAddress());
    return { owner, alice, bob, carol, feed, protocol };
  }
  it("starts with the fixed supply in the protocol treasury", async function () {
    const { protocol } = await deploy();
    expect(await protocol.totalSupply()).to.equal(ethers.parseEther("100000000"));
    expect(await protocol.balanceOf(await protocol.getAddress())).to.equal(ethers.parseEther("100000000"));
  });
  it("mints a case-insensitive unique username and awards once", async function () {
    const { alice, protocol } = await deploy();
    const fee = await protocol.mintFeeWei();
    await protocol.connect(alice).mintUsername("NAMEisMamun", { value: fee });
    expect(await protocol.usernameOwner("nameismamun")).to.equal(alice.address);
    expect(await protocol.balanceOf(alice.address)).to.equal(ethers.parseEther("1000"));
    await expect(protocol.connect(alice).mintUsername("anothername", { value: fee })).to.be.revertedWith("NAME: wallet already has username");
  });
  it("prevents duplicate usernames regardless of case", async function () {
    const { alice, bob, protocol } = await deploy();
    const fee = await protocol.mintFeeWei();
    await protocol.connect(alice).mintUsername("Mamun_01", { value: fee });
    await expect(protocol.connect(bob).mintUsername("MAMUN_01", { value: fee })).to.be.revertedWith("NAME: username unavailable");
  });
  it("resolves payments to the current username owner after transfer", async function () {
    const { alice, bob, carol, protocol } = await deploy();
    const fee = await protocol.mintFeeWei();
    await protocol.connect(alice).mintUsername("mamun", { value: fee });
    await protocol.connect(alice).transferName(carol.address, ethers.parseEther("10"));
    await protocol.connect(alice).transferUsername(bob.address);
    await protocol.connect(carol).sendNameToUsername("MAMUN", ethers.parseEther("10"));
    expect(await protocol.balanceOf(bob.address)).to.equal(ethers.parseEther("10"));
    expect(await protocol.usernameOwner("mamun")).to.equal(bob.address);
  });
  it("rejects a stale oracle price", async function () {
    const { feed, protocol } = await deploy();
    await feed.setUpdatedAt(1);
    await expect(protocol.mintFeeWei()).to.be.revertedWith("NAME: stale oracle");
  });
  it("rejects invalid username characters", async function () {
    const { alice, protocol } = await deploy();
    const fee = await protocol.mintFeeWei();
    await expect(protocol.connect(alice).mintUsername("bad name", { value: fee })).to.be.revertedWith("NAME: use a-z, 0-9, underscore");
  });
});
