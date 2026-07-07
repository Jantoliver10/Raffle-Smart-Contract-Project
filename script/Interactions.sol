//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Script, console} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "test/mocks/LinkToken.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";
import {CodeConstants} from "./CodeConstants.s.sol";

uint256 constant ETH_ANVIL_CHAIN_ID = 31337;

contract CreateSubscription is Script {
    function _startBroadcastWithPrivateKey() internal {
        uint256 privateKey = vm.envOr("PRIVATE_KEY", uint256(0));
        if (privateKey != 0) {
            vm.startBroadcast(privateKey);
        } else {
            vm.startBroadcast();
        }
    }

    function createSubscriptionUsingConfig() public returns (uint256) {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,,,) = helperConfig.getConfig();

        return createSubscription(vrfCoordinator);
    }

    function run() external returns (uint256) {
        return createSubscriptionUsingConfig();
    }

    function createSubscription(address vrfCoordinator) public returns (uint256) {
        if (vrfCoordinator == address(0) || vrfCoordinator == address(0x0000000000000000000000000000000000000001)) {
            console.log("No VRF coordinator configured. Deploying a local mock...");
            _startBroadcastWithPrivateKey();
            VRFCoordinatorV2_5Mock coordinator = new VRFCoordinatorV2_5Mock(0, 0, 0);
            vm.stopBroadcast();
            vrfCoordinator = address(coordinator);
        }

        console.log("Creating subscription on ChainID:", block.chainid);
        console.log("VRF coordinator:", vrfCoordinator);

        _startBroadcastWithPrivateKey();
        uint256 subId = VRFCoordinatorV2_5Mock(vrfCoordinator).createSubscription();
        vm.stopBroadcast();

        console.log("Subscription ID:", subId);
        return subId;
    }
}

contract FundSubscription is Script, CodeConstants {
    uint256 public constant FUND_AMOUNT = 3 ether;

    function _startBroadcastWithPrivateKey() internal {
        uint256 privateKey = vm.envOr("PRIVATE_KEY", uint256(0));
        if (privateKey != 0) {
            vm.startBroadcast(privateKey);
        } else {
            vm.startBroadcast();
        }
    }

    function fundSubscriptionUsingConfig() public {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,, uint256 subscriptionId,) = helperConfig.getConfig();
        address linkToken = helperConfig.getLinkToken();

        if (subscriptionId == 0) {
            CreateSubscription createSub = new CreateSubscription();
            uint256 updatedSubId = createSub.run();
            subscriptionId = updatedSubId;
            console.log("New SubId Created! ", subscriptionId);
        }

        fundSubscription(vrfCoordinator, subscriptionId, linkToken);
    }

    function fundSubscription(address vrfCoordinator, uint256 subscriptionId, address linkToken) public {
        console.log("Funding subscription: ", subscriptionId);
        console.log("Using vrfCoordinator: ", vrfCoordinator);
        console.log("On chainId: ", block.chainid);

        if (block.chainid == ETH_ANVIL_CHAIN_ID) {
            _startBroadcastWithPrivateKey();
            VRFCoordinatorV2_5Mock(vrfCoordinator).fundSubscription(subscriptionId, FUND_AMOUNT);
            vm.stopBroadcast();
        } else {
            console.log(LinkToken(linkToken).balanceOf(msg.sender));
            console.log(msg.sender);
            console.log(LinkToken(linkToken).balanceOf(address(this)));
            console.log(address(this));
            _startBroadcastWithPrivateKey();
            LinkToken(linkToken).transferAndCall(vrfCoordinator, FUND_AMOUNT, abi.encode(subscriptionId));
            vm.stopBroadcast();
        }
    }

    function run() public {
        fundSubscriptionUsingConfig();
    }
}

contract AddConsumer is Script {
    function _startBroadcastWithPrivateKey() internal {
        uint256 privateKey = vm.envOr("PRIVATE_KEY", uint256(0));
        if (privateKey != 0) {
            vm.startBroadcast(privateKey);
        } else {
            vm.startBroadcast();
        }
    }

    function run() external {
        address raffle = DevOpsTools.get_most_recent_deployment("MyContract", block.chainid);
        addConsumerUsingConfig(raffle);
    }

    function addConsumerUsingConfig(address raffle) public {
        HelperConfig helperConfig = new HelperConfig();
        (,, address vrfCoordinator,, uint256 subscriptionId,) = helperConfig.getConfig();

        if (subscriptionId == 0) {
            CreateSubscription createSub = new CreateSubscription();
            subscriptionId = createSub.run();
        }

        _startBroadcastWithPrivateKey();
        VRFCoordinatorV2_5Mock(vrfCoordinator).addConsumer(subscriptionId, raffle);
        vm.stopBroadcast();
    }
}
