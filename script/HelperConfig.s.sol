//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

//Imports
import {Script} from "forge-std/Script.sol";
import {LinkToken} from "test/mocks/LinkToken.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";

/**
 * @title HelperConfig
 * @author Jan Njaratina
 * @notice This contract provides configuration for different networks, including entrance fees, intervals, VRF coordinator addresses, gas lanes, callback gas limits, subscription IDs, and LINK token addresses.
 * @dev This contract is used to manage network-specific configurations for the Raffle contract.
 */

contract HelperConfig is Script {
    uint96 private constant MOCK_BASE_FEE = 0;
    uint96 private constant MOCK_GAS_PRICE_LINK = 0;
    int256 private constant MOCK_WEI_PER_UNIT_LINK = 1;

    struct NetworkConfig {
        uint256 entranceFee;
        uint256 interval;
        address vrfCoordinator;
        bytes32 gasLane;
        uint32 callbackGasLimit;
        uint256 subscriptionId;
        address linkToken;
    }

    // State variable for the test
    NetworkConfig public localNetworkConfig;

    constructor() {
        if (block.chainid == 11155111) {
            localNetworkConfig = getSepoliaEthConfig();
        } else {
            localNetworkConfig = getLocalConfig();
        }
    }

    function getSepoliaEthConfig() public pure returns (NetworkConfig memory) {
        return NetworkConfig({
            entranceFee: 0.01 ether, // 0.01ETH
            interval: 30, // 30 seconds
            vrfCoordinator: address(0x9DdfaCa8183c41ad55329BdeeD9F6A8d53168B1B), // Sepolia VRF Coordinator
            gasLane: bytes32(0x787d74caea10b2b357790d5b5247c2f63d1d91572a9846f780606e4d953677ae),
            callbackGasLimit: 500000, // 500,000 gas
            subscriptionId: 0,
            linkToken: address(0x779877A7B0D9E8603169DdbD7836e478b4624789)
        });
    }

    function getLocalConfig() public pure returns (NetworkConfig memory) {
        return NetworkConfig({
            entranceFee: 0.01 ether,
            interval: 30,
            vrfCoordinator: address(0x0000000000000000000000000000000000000001),
            gasLane: bytes32(0),
            callbackGasLimit: 500000,
            subscriptionId: 0,
            linkToken: address(0)
        });
    }

    function getOrCreateAnvilEthConfig() internal returns (NetworkConfig memory) {
        if (
            localNetworkConfig.vrfCoordinator != address(0)
                && localNetworkConfig.vrfCoordinator != address(0x0000000000000000000000000000000000000001)
        ) {
            return localNetworkConfig;
        }

        vm.startBroadcast();
        VRFCoordinatorV2_5Mock vrfCoordinatorMock =
            new VRFCoordinatorV2_5Mock(MOCK_BASE_FEE, MOCK_GAS_PRICE_LINK, MOCK_WEI_PER_UNIT_LINK);
        LinkToken linkToken = new LinkToken();
        vm.stopBroadcast();

        localNetworkConfig = NetworkConfig({
            entranceFee: 0.01 ether,
            interval: 30,
            vrfCoordinator: address(vrfCoordinatorMock),
            gasLane: bytes32(0),
            callbackGasLimit: 500000,
            subscriptionId: 0,
            linkToken: address(linkToken)
        });

        return localNetworkConfig;
    }

    function getConfig() external view returns (uint256, uint256, address, bytes32, uint256, uint32) {
        NetworkConfig memory config = localNetworkConfig;
        return (
            config.entranceFee,
            config.interval,
            config.vrfCoordinator,
            config.gasLane,
            config.subscriptionId,
            config.callbackGasLimit
        );
    }

    function getLinkToken() external view returns (address) {
        return localNetworkConfig.linkToken;
    }
}
