// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

// Chainlink VRF imports - use the default paths from chainlink-evm
import {VRFConsumerBaseV2Plus} from "@chainlink/contracts/src/v0.8/vrf/VRFConsumerBaseV2Plus.sol";
import {IVRFCoordinatorV2Plus} from "@chainlink/contracts/src/v0.8/vrf/interfaces/IVRFCoordinatorV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/libraries/VRFV2PlusClient.sol";
import {AutomationCompatible} from "@chainlink/contracts/src/v0.8/automation/AutomationCompatible.sol";

//Errors
error Raffle__NotEnoughETHEntered();
error Raffle__NoPlayers();
error Raffle__IntervalNotPassed();
error Raffle__TransferFailed();
error Raffle__RaffleNotOpen();
error Raffle__UpkeepNotNeeded(uint256 currentBalance, uint256 numPlayers, uint256 raffleState);

/**
 * @author Jan Njaratina
 * @title Raffle
 * @dev A simple raffle contract where participants can enter by paying an entrance fee.
 * @notice This contract is for demonstration purposes and should not be used in production without proper security audits and enhancements.
 */

contract Raffle is VRFConsumerBaseV2Plus, AutomationCompatible {
    //Enums
    enum RaffleState {
        OPEN,
        CALCULATING
    }

    //Events
    event EnteredRaffle(address indexed player);
    event WinnerPicked(address indexed player);
    event RequestedRaffleWinner(uint256 indexed requestId, uint256 numWords);

    // State variables
    address payable[] private s_players;
    address private s_recentWinner;
    uint256 private immutable i_entranceFee;
    //@dev Duration of the raffle in seconds
    uint256 private immutable i_interval;
    uint256 private s_lastTimeStamp;
    RaffleState private s_raffleState;

    // VRF state
    IVRFCoordinatorV2Plus private immutable i_vrfCoordinator;
    uint256 private immutable i_subscriptionId;
    bytes32 private immutable i_gasLane;
    uint32 private immutable i_callbackGasLimit;
    uint16 private constant REQUEST_CONFIRMATIONS = 3;
    uint32 private constant NUM_WORDS = 1;
    uint256 private s_requestId;

    constructor(
        uint256 entranceFee,
        uint256 interval,
        address vrfCoordinator,
        uint256 subscriptionId,
        bytes32 gasLane,
        uint32 callbackGasLimit
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        // Initialize variables
        i_entranceFee = entranceFee;
        i_interval = interval;
        s_lastTimeStamp = block.timestamp;
        s_raffleState = RaffleState.OPEN;
        i_vrfCoordinator = IVRFCoordinatorV2Plus(vrfCoordinator);
        i_subscriptionId = subscriptionId;
        i_gasLane = gasLane;
        i_callbackGasLimit = callbackGasLimit;
    }

    //functions
    function enterRaffle() external payable {
        if (msg.value < i_entranceFee) revert Raffle__NotEnoughETHEntered();
        if (s_raffleState != RaffleState.OPEN) revert Raffle__RaffleNotOpen();
        s_players.push(payable(msg.sender));
        emit EnteredRaffle(msg.sender);
    }

    /**
     * @notice Callback function used by VRF Coordinator
     */

    function fulfillRandomWords(
        uint256,
        /*requestId*/
        uint256[] calldata randomWords
    )
        internal
        override
    {
        if (s_players.length == 0) revert Raffle__NoPlayers();

        uint256 indexOfWinner = randomWords[0] % s_players.length;
        address payable recentWinner = s_players[indexOfWinner];
        s_recentWinner = recentWinner;

        // Reset players before transfer (checks-effects-interactions)
        delete s_players;
        s_lastTimeStamp = block.timestamp;
        s_raffleState = RaffleState.OPEN;

        // Transfer the contract balance to the winner
        (bool success,) = recentWinner.call{value: address(this).balance}("");
        if (!success) revert Raffle__TransferFailed();

        emit WinnerPicked(recentWinner);
    }

    /**
     * @notice Chainlink Automation check function.
     */
    function canPerformUpkeep() internal view returns (bool) {
        bool isOpen = s_raffleState == Raffle.RaffleState.OPEN;
        bool timePassed = (block.timestamp - s_lastTimeStamp) >= i_interval;
        bool hasPlayers = s_players.length > 0;
        return (isOpen && timePassed && hasPlayers);
    }

    function checkUpkeep(bytes calldata) external view override returns (bool upkeepNeeded, bytes memory) {
        upkeepNeeded = canPerformUpkeep();
        return (upkeepNeeded, "");
    }

    /**
     * @notice Chainlink Automation perform function.
     */

    function performUpkeep(
        bytes calldata /* performData */
    )
        external
        override
    {
        // 1. Double check if upkeep is needed
        if (!canPerformUpkeep()) {
            revert Raffle__UpkeepNotNeeded(address(this).balance, s_players.length, uint256(s_raffleState));
        }

        // 2. Update state to CALCULATING
        s_raffleState = RaffleState.CALCULATING;

        // 3. Request random words from VRF
        s_requestId = i_vrfCoordinator.requestRandomWords(
            VRFV2PlusClient.RandomWordsRequest({
                keyHash: i_gasLane,
                subId: i_subscriptionId,
                requestConfirmations: REQUEST_CONFIRMATIONS,
                callbackGasLimit: i_callbackGasLimit,
                numWords: NUM_WORDS,
                extraArgs: VRFV2PlusClient._argsToBytes(VRFV2PlusClient.ExtraArgsV1({nativePayment: true}))
            })
        );
        emit RequestedRaffleWinner(s_requestId, NUM_WORDS);
    }

    //Getter Functions
    function getRecentWinner() external view returns (address) {
        return s_recentWinner;
    }

    function getEntranceFee() external view returns (uint256) {
        return i_entranceFee;
    }

    function getInterval() external view returns (uint256) {
        return i_interval;
    }

    function getLastTimeStamp() external view returns (uint256) {
        return s_lastTimeStamp;
    }

    function getRaffleState() external view returns (RaffleState) {
        return s_raffleState;
    }

    function getPlayer(uint256 index) external view returns (address) {
        return s_players[index];
    }

    function getPlayerCount() external view returns (uint256) {
        return s_players.length;
    }

    function getRequestId() external view returns (uint256) {
        return s_requestId;
    }

    function getWinner() external view returns (address) {
        return s_recentWinner;
    }

    function getVrfCoordinator() external view returns (address) {
        return address(i_vrfCoordinator);
    }

    function getSubscriptionId() external view returns (uint256) {
        return i_subscriptionId;
    }

    function getGasLane() external view returns (bytes32) {
        return i_gasLane;
    }

    function getCallbackGasLimit() external view returns (uint32) {
        return i_callbackGasLimit;
    }
}
