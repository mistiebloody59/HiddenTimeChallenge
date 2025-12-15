import { DeployFunction } from "hardhat-deploy/types";
import { HardhatRuntimeEnvironment } from "hardhat/types";

const func: DeployFunction = async function (hre: HardhatRuntimeEnvironment) {
  const { deployer } = await hre.getNamedAccounts();
  const { deploy } = hre.deployments;

  const deployedHiddenTimeChallenge = await deploy("HiddenTimeChallenge", {
    from: deployer,
    log: true,
  });

  console.log(`HiddenTimeChallenge contract: `, deployedHiddenTimeChallenge.address);
};
export default func;
func.id = "deploy_hiddenTimeChallenge"; // id required to prevent reexecution
func.tags = ["HiddenTimeChallenge"];
