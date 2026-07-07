//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

//Import the Raffle contract
import {Raffle} from "../src/Raffle.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {Script} from "forge-std/Script.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {CreateSubscription, FundSubscription, AddConsumer} from "./Interactions.sol";

contract DeployRaffle is Script {
    function _startBroadcastWithPrivateKey() internal returns (bool) {
        uint256 privateKey = vm.envOr("PRIVATE_KEY", uint256(0));
        if (privateKey != 0) {
            vm.startBroadcast(privateKey);
            return true;
        }
        // If no PRIVATE_KEY is provided, do not call vm.startBroadcast()
        // to avoid "a broadcast is active already" errors in forked tests.
        return false;
    }

    function run() external returns (Raffle, HelperConfig) {
        HelperConfig helperConfig = new HelperConfig();
        (
            uint256 entranceFee,
            uint256 interval,
            address vrfCoordinator,
            bytes32 gasLane,
            uint256 subscriptionId,
            uint32 callbackGasLimit
        ) = helperConfig.getConfig();
        address linkToken = helperConfig.getLinkToken();

        bool started = _startBroadcastWithPrivateKey();
        if (vrfCoordinator == address(0x0000000000000000000000000000000000000001) || vrfCoordinator == address(0)) {
            VRFCoordinatorV2_5Mock coordinator = new VRFCoordinatorV2_5Mock(0, 0, 1);
            uint256 subId = coordinator.createSubscription();
            coordinator.fundSubscription(subId, 10 ether);
            Raffle newRaffle = new Raffle(entranceFee, interval, address(coordinator), subId, gasLane, callbackGasLimit);
            coordinator.addConsumer(subId, address(newRaffle));
            if (started) vm.stopBroadcast();
            return (newRaffle, helperConfig);
        }

        if (subscriptionId == 0) {
            CreateSubscription createSub = new CreateSubscription();
            subscriptionId = createSub.createSubscription(vrfCoordinator);

            FundSubscription fundSub = new FundSubscription();
            fundSub.fundSubscription(vrfCoordinator, subscriptionId, linkToken);
        }

        Raffle raffle = new Raffle(entranceFee, interval, vrfCoordinator, subscriptionId, gasLane, callbackGasLimit);

        // Add consumer for real network (Sepolia)
        if (vrfCoordinator != address(0) && vrfCoordinator != address(0x0000000000000000000000000000000000000001)) {
            if (started) vm.stopBroadcast();
            AddConsumer addConsumer = new AddConsumer();
            addConsumer.addConsumerUsingConfig(address(raffle));
            if (started) _startBroadcastWithPrivateKey();
        }

        if (started) vm.stopBroadcast();
        return (raffle, helperConfig);
    }
}
