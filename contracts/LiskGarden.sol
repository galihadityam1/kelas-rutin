// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

contract LiskGarden {
    enum GrowthStage {
        SEED,
        SPROUT,
        GROWING,
        BLOOMING
    }

    struct Plant {
        GrowthStage stage;
        uint256 id;
        address owner;
        uint256 plantedTime;
        uint256 lastWatered;
        uint8 waterLevel;
        bool exist;
        bool isDead;
    }

    mapping(uint256 => Plant) public plants;
    mapping(address => uint256[]) public userPlants;
    uint256 public plantCounter;
    address public owner;

    uint256 public constant PLANT_PRICE = 0.001 ether;
    uint256 public constant HARVEST_REWARD = 0.003 ether;
    uint256 public constant STAGE_DURATION = 1 minutes;
    uint256 public constant WATER_DEPLETION_INTERVAL = 30 seconds;
    uint8 public constant WATER_DEPLETION_RATE = 2;

    event PlantSeeded(address indexed owner, uint256 indexed plantId);
    event PlantWatered(uint256 indexed plantId, uint8 newWaterLevel);
    event PlantHarvested(
        uint256 indexed plantId,
        address indexed owner,
        uint256 reward
    );
    event StageAdvanced(uint256 indexed plantId, GrowthStage newStage);
    event PlantDied(uint256 indexed plantId);

    constructor() {
        owner = msg.sender;
    }

    function plantSeed() external payable returns (uint256) {
        require(msg.value >= PLANT_PRICE, "Insufficient payment to plant");

        plantCounter++;
        uint256 id = plantCounter;

        plants[id] = Plant({
            id: id,
            owner: msg.sender,
            stage: GrowthStage.SEED,
            plantedTime: block.timestamp,
            lastWatered: block.timestamp,
            waterLevel: 100,
            exist: true,
            isDead: false
        });

        userPlants[msg.sender].push(id);

        emit PlantSeeded(msg.sender, id);
        return id;
    }

    function calculateWaterLevel(uint256 plantId) public view returns (uint8) {
        Plant memory plant = plants[plantId];
        if (!plant.exist || plant.isDead) return 0;

        uint256 timeSinceWatered = block.timestamp - plant.lastWatered;
        uint256 depletionIntervals = timeSinceWatered /
            WATER_DEPLETION_INTERVAL;
        uint256 waterLost = depletionIntervals * WATER_DEPLETION_RATE;

        if (waterLost >= uint256(plant.waterLevel)) return 0;

        uint256 newLevel = uint256(plant.waterLevel) - waterLost;
        // forge-lint: disable-next-line(unsafe-typecast)
        return uint8(newLevel);
    }

    function updateWaterLevel(uint256 plantId) internal returns (uint8) {
        Plant storage plant = plants[plantId];
        if (!plant.exist) return 0;
        uint8 currentWaterLevel = calculateWaterLevel(plantId);

        if (currentWaterLevel == 0 && !plant.isDead) {
            plant.isDead = true;
            emit PlantDied(plantId);
        }

        plant.waterLevel = currentWaterLevel;
        return currentWaterLevel;
    }

    function waterPlant(uint256 plantId) external onlyLive(plantId) {
        Plant storage plant = plants[plantId];
        require(plant.owner == msg.sender, "Only owner can water");

        plant.waterLevel = 100;
        plant.lastWatered = block.timestamp;

        emit PlantWatered(plantId, plant.waterLevel);

        updatePlantStage(plantId);
    }

    function updatePlantStage(uint256 plantId) public onlyLive(plantId) {
        Plant storage plant = plants[plantId];

        updateWaterLevel(plantId);
        if (plant.isDead) return;

        uint256 timeSincePlanted = block.timestamp - plant.plantedTime;
        GrowthStage oldStage = plant.stage;
        GrowthStage newStage = oldStage;

        if (timeSincePlanted >= 3 * STAGE_DURATION) {
            newStage = GrowthStage.BLOOMING;
        } else if (timeSincePlanted >= 2 * STAGE_DURATION) {
            newStage = GrowthStage.GROWING;
        } else if (timeSincePlanted >= STAGE_DURATION) {
            newStage = GrowthStage.SPROUT;
        } else {
            newStage = GrowthStage.SEED;
        }

        if (newStage != oldStage) {
            plant.stage = newStage;
            emit StageAdvanced(plantId, newStage);
        }
    }

    function harvestPlant(uint256 plantId) external onlyLive(plantId) {
        Plant storage plant = plants[plantId];
        require(plant.owner == msg.sender, "Not owner");
        require(!plant.isDead, "Plant is dead");

        updatePlantStage(plantId);
        require(plant.stage == GrowthStage.BLOOMING, "Not ready to harvest");

        plant.exist = false;

        emit PlantHarvested(plantId, msg.sender, HARVEST_REWARD);

        (bool success, ) = payable(msg.sender).call{value: HARVEST_REWARD}("");
        require(success, "Reward transfer failed");
    }

    modifier onlyLive(uint256 plantId) {
        _onlyLive(plantId);
        _;
    }

    function _onlyLive(uint256 plantId) internal view {
        require(plants[plantId].exist, "Plant does not exist");
        require(!plants[plantId].isDead, "Plant is dead");
    }
}
