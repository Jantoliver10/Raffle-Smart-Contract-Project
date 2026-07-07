//SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

//Imports
import {Script} from "forge-std/Script.sol";
import {Raffle, Raffle__NotEnoughETHEntered, Raffle__RaffleNotOpen} from "../../src/Raffle.sol";
import {HelperConfig} from "../../script/HelperConfig.s.sol";
import {Test} from "forge-std/Test.sol";
import {DeployRaffle} from "../../script/DeployRaffle.s.sol";
import {Vm} from "forge-std/Vm.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";

/**
 * @title Testing the Raffle for any vulnerability
 * @author Jan Njaratina
 * @notice Basic and Common test
 */

contract RaffleTest is Test {
    //Events
    event EnteredRaffle(address indexed player);

    //Initializing the Raffle and HelperConfig contracts
    Raffle private raffle;
    HelperConfig public helperConfig;

    //State varibles for the test
    uint256 entranceFee;
    uint256 interval;
    uint256 subscriptionId;
    address vrfCoordinator;
    bytes32 gasLane;
    uint32 callbackGasLimit;

    //Fake player address and starting balance for testing
    address public PLAYER = makeAddr("player");
    uint256 public constant STARTING_USER_BALANCE = 10 ether;

    // Modifier to set up the test environment before each test case
    modifier raffleEnteredAndTimePassed() {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        _;
    }

    function setUp() external {
        //New instance of the DeployRaffle contract to deploy the Raffle contract
        DeployRaffle deployer = new DeployRaffle();
        //unpacking the DeployerRaffle.sol
        (raffle, helperConfig) = deployer.run();
        vm.deal(PLAYER, STARTING_USER_BALANCE);
        //Unpacking the HelperConfig.sol
        (
            uint256 configEntranceFee,
            uint256 configInterval,
            address configCoordinator,
            bytes32 configGasLane,
            uint256 configSubscriptionId,
            uint32 configCallbackGasLimit
        ) = helperConfig.getConfig();
        entranceFee = configEntranceFee;
        interval = configInterval;
        gasLane = configGasLane;
        subscriptionId = configSubscriptionId;
        callbackGasLimit = configCallbackGasLimit;
        vrfCoordinator = raffle.getVrfCoordinator();
    }

    //Test is starting
    function testRaffleInitializesInOpenState() external view {
        //Assert that the raffle is in the OPEN state
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testRaffleEntranceFee() public {
        vm.prank(PLAYER);
        vm.expectRevert(Raffle__NotEnoughETHEntered.selector);
        raffle.enterRaffle();
    }

    function testRecordEnteredPlayer() public {
        vm.prank(PLAYER);

        raffle.enterRaffle{value: entranceFee}();

        address playerRecorded = raffle.getPlayer(0);
        assert(playerRecorded == PLAYER);
    }

    function testEmitEventOnEntrance() public {
        vm.prank(PLAYER);

        vm.expectEmit(true, false, false, false, address(raffle));
        emit EnteredRaffle(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
    }

    function testDontLetPlayerEnterCalculating() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        vm.expectRevert(Raffle__RaffleNotOpen.selector);
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
    }

    function testCheckUpkeepReturnsFalseIfNoBalance() public {
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        (bool upkeepNeeded,) = raffle.checkUpkeep("");
        assert(!upkeepNeeded);
    }

    function testCheckUpkeepReturnsFalseIfRaffleNotOpen() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        Raffle.RaffleState raffleState = raffle.getRaffleState();

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(raffleState == Raffle.RaffleState.CALCULATING);
        assert(upkeepNeeded == false);
    }

    function testCheckUpkeepReturnsFalseIfEnoughTimeHasNotPassed() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(!upkeepNeeded);
    }

    function testCheckUpkeepReturnsTrueWhenParametersAreGood() public {
        vm.prank(PLAYER);
        raffle.enterRaffle{value: entranceFee}();
        vm.warp(block.timestamp + interval + 1);
        vm.roll(block.number + 1);

        (bool upkeepNeeded,) = raffle.checkUpkeep("");

        assert(upkeepNeeded);
    }

    function testPerformUpkeepRaffleStateEmitsRequestedId() public raffleEnteredAndTimePassed {
        vm.recordLogs();
        raffle.performUpkeep(""); //emits requestId
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        Raffle.RaffleState raffleState = raffle.getRaffleState();

        assert(uint256(requestId) > 0);
        assert(uint256(raffleState) == 1);
    }

    function testFulfillRandomWordsCanOnlyBeCalledAfterPerformUpkeep() public raffleEnteredAndTimePassed {
        // Arrange
        uint256 fakeRequestId = 0;

        // Act / Assert: fulfilling before performUpkeep should revert
        vm.expectRevert();
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(fakeRequestId, address(raffle));
    }

    function testFulfillRandomWordsPicksAWinnerResetsAndSendsMoney() public raffleEnteredAndTimePassed {
        // Arrange

        uint256 additionalEntrants = 3;
        uint256 startingIndex = 1;

        for (uint256 i = startingIndex; i < startingIndex + additionalEntrants; i++) {
            address player = address(uint160(i));
            hoax(player, STARTING_USER_BALANCE);
            raffle.enterRaffle{value: entranceFee}();
        }
        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        //  Act
        address[] memory players = new address[](additionalEntrants + 1);
        players[0] = PLAYER;
        for (uint256 i = 0; i < additionalEntrants; i++) {
            players[i + 1] = address(uint160(i + startingIndex));
        }

        uint256[] memory startingBalances = new uint256[](players.length);
        for (uint256 i = 0; i < players.length; i++) {
            startingBalances[i] = players[i].balance;
        }

        vm.recordLogs();
        raffle.performUpkeep(""); // emits requestId
        uint256 requestId = raffle.getRequestId();

        // Pretend to be Chainlink VRF
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(requestId, address(raffle));

        // Assert
        address recentWinner = raffle.getRecentWinner();
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        uint256 endingTimeStamp = raffle.getLastTimeStamp();
        uint256 prize = entranceFee * (additionalEntrants + 1);

        // find winner starting balance
        uint256 winnerStartingBalance = 0;
        for (uint256 i = 0; i < players.length; i++) {
            if (players[i] == recentWinner) {
                winnerStartingBalance = startingBalances[i];
                break;
            }
        }

        assert(uint256(raffleState) == 0);
        assert(recentWinner.balance == winnerStartingBalance + prize);
        assert(endingTimeStamp > startingTimeStamp);
    }
}
