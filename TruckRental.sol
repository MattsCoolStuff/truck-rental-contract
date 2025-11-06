// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * TruckRental — rubric-complete rental contract adapted for truck rentals.
 * - Owner is the deployer.
 * - Fleet owner wallet can be set at deploy time (often same as owner).
 * - Renter applies, owner starts rental, renter pays daily rate.
 * - Includes: events, modifiers, public functions, ownership transfer.
 */
contract TruckRental {
    // ======== Ownership ========
    address public owner;

    // ======== Core State ========
    address public fleetOwner;
    address public renter;

    string public truckVIN;          // Identifier for the truck
    uint256 public dailyRateWei;     // Price per day in wei
    uint256 public securityDeposit;  // For demo, tracked but not programmatically enforced

    bool public isRented;
    uint256 public nextReturnDue;    // unix timestamp for next daily payment/return check

    // Optional mileage tracking (for demo purposes)
    uint256 public odometerStart;
    uint256 public odometerEnd;
    uint256 public maxMilesPerDay;   // soft limit (not enforced with penalties in this demo)

    // ======== Events ========
    event RenterApplied(address indexed applicant);
    event RentalStarted(
        address indexed renter,
        uint256 startTime,
        uint256 firstReturnDue,
        uint256 odoStart
    );
    event DailyRatePaid(
        address indexed renter,
        uint256 amount,
        uint256 paidAt,
        uint256 nextReturnDue
    );
    event RentalEnded(address indexed endedBy, uint256 endedAt, uint256 odoEnd);
    event Withdrawal(address indexed to, uint256 amount);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    // ======== Modifiers ========
    modifier onlyOwner() {
        require(msg.sender == owner, "Only owner");
        _;
    }

    modifier onlyRenter() {
        require(msg.sender == renter, "Only renter");
        _;
    }

    modifier inState(bool _rented) {
        require(isRented == _rented, _rented ? "Rental not active" : "Rental already active");
        _;
    }

    // ======== Constructor (initial conditions) ========
    constructor(
        address _fleetOwner,
        string memory _truckVIN,
        uint256 _dailyRateWei,
        uint256 _securityDeposit,
        uint256 _maxMilesPerDay
    ) {
        require(_fleetOwner != address(0), "Invalid fleet owner");
        require(_dailyRateWei > 0, "Daily rate must be > 0");
        owner = msg.sender;
        fleetOwner = _fleetOwner;
        truckVIN = _truckVIN;
        dailyRateWei = _dailyRateWei;
        securityDeposit = _securityDeposit;
        maxMilesPerDay = _maxMilesPerDay;

        isRented = false;
        nextReturnDue = 0;
        odometerStart = 0;
        odometerEnd = 0;
    }

    // ======== Public / External Functions ========

    /// Prospective renter signals interest before rental is started
    function applyToRent() external inState(false) {
        require(renter == address(0) || renter == msg.sender, "Another renter already applied");
        renter = msg.sender;
        emit RenterApplied(msg.sender);
    }

    /// Owner starts the rental after screening & logistics; sets first due timestamp and optional starting odometer
    function startRental(
        uint256 firstReturnDue,
        uint256 _odometerStart
    ) external onlyOwner inState(false) {
        require(renter != address(0), "No renter applied");
        require(firstReturnDue > block.timestamp, "First due must be future");
        isRented = true;
        nextReturnDue = firstReturnDue;
        odometerStart = _odometerStart;
        emit RentalStarted(renter, block.timestamp, nextReturnDue, odometerStart);
    }

    /// Renter pays exactly one day of rental
    function payDailyRate() external payable onlyRenter inState(true) {
        require(msg.value == dailyRateWei, "Must pay exactly dailyRateWei");
        // Demo grace window of 12 hours after due time
        require(block.timestamp <= nextReturnDue + 12 hours, "Payment too late for demo window");
        // Advance next due by 1 day (simple demo)
        nextReturnDue += 1 days;
        emit DailyRatePaid(msg.sender, msg.value, block.timestamp, nextReturnDue);
    }

    /// End the rental (either owner or renter can end in this demo)
    function endRental(uint256 _odometerEnd) external inState(true) {
        require(msg.sender == owner || msg.sender == renter, "Only owner or renter");
        isRented = false;
        odometerEnd = _odometerEnd;
        emit RentalEnded(msg.sender, block.timestamp, odometerEnd);
    }

    /// Fleet owner (or owner) withdraws contract balance
    function withdraw(uint256 amount) external {
        require(msg.sender == fleetOwner || msg.sender == owner, "Only fleetOwner/owner");
        require(amount <= address(this).balance, "Insufficient balance");
        (bool ok, ) = payable(fleetOwner).call{value: amount}("");
        require(ok, "Withdraw failed");
        emit Withdrawal(fleetOwner, amount);
    }

    // ======== Admin / Owner Utilities ========

    /// Transfer contract owner role
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Zero address");
        address prev = owner;
        owner = newOwner;
        emit OwnershipTransferred(prev, newOwner);
    }

    /// Adjust daily rate (owner)
    function setDailyRateWei(uint256 newRateWei) external onlyOwner {
        require(newRateWei > 0, "Daily rate must be > 0");
        dailyRateWei = newRateWei;
    }

    /// Set new fleet owner wallet (owner)
    function setFleetOwner(address newFleetOwner) external onlyOwner {
        require(newFleetOwner != address(0), "Zero address");
        fleetOwner = newFleetOwner;
    }

    /// Optional: update VIN metadata (owner)
    function setTruckVIN(string calldata newVIN) external onlyOwner {
        truckVIN = newVIN;
    }

    /// Optional: adjust max miles/day hint (owner)
    function setMaxMilesPerDay(uint256 newMax) external onlyOwner {
        maxMilesPerDay = newMax;
    }

    // ======== View Helpers ========
    function getSummary()
        external
        view
        returns (
            address _owner,
            address _fleetOwner,
            address _renter,
            string memory _truckVIN,
            uint256 _dailyRateWei,
            uint256 _securityDeposit,
            bool _isRented,
            uint256 _nextReturnDue,
            uint256 _odoStart,
            uint256 _odoEnd,
            uint256 _maxMilesPerDay,
            uint256 contractBalance
        )
    {
        return (
            owner,
            fleetOwner,
            renter,
            truckVIN,
            dailyRateWei,
            securityDeposit,
            isRented,
            nextReturnDue,
            odometerStart,
            odometerEnd,
            maxMilesPerDay,
            address(this).balance
        );
    }
}
