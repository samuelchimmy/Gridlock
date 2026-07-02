// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title GridlockGame
 * @notice Transparent on-chain economy for Gridlock block battle game.
 * @dev Handles Blitz leaderboard pools (hourly) and 1v1 match escrow.
 *      All balances and results are publicly readable.
 *      Dev rake is hardcoded and cannot be changed after deploy.
 */

interface IERC20 {
    function transferFrom(address, address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

contract GridlockGame {
    address public immutable owner;
    address public immutable devWallet;

    address public constant USDm = 0x4F604735c1cF31399C6E711D5962b2B3E0225AD3;
    address public constant USDT  = 0x48065fbBE25f71C9282ddf5e1cD6D6A887483D5e;
    address public constant USDC  = 0xcebA9300f2b948710d2653dD7B07f33A8B32118C;

    uint256 public constant ENTRY_FEE    = 0.10e6; // 0.10 in 6 decimal tokens
    uint256 public constant MATCH_RAKE   = 15; // 15% dev on 1v1
    uint256 public constant BLITZ_RAKE   = 30; // 30% dev on blitz

    // ── Blitz (hourly pool) ─────────────────────────────────────────────────
    struct BlitzHour {
        uint256 pool;
        address[] players;
        mapping(address => uint256) scores;
        mapping(address => bool) entered;
        bool resolved;
    }
    mapping(uint256 => BlitzHour) private blitzHours; // key = block.timestamp / 3600

    // ── 1v1 Match escrow ────────────────────────────────────────────────────
    enum MatchStatus { Open, Active, Resolved, Cancelled }
    struct Match {
        address player1;
        address player2;
        address token;
        uint256 pot;          // total deposited (2 × ENTRY_FEE)
        MatchStatus status;
        address winner;
    }
    mapping(bytes32 => Match) public matches;

    // ── Bot Battle leaderboard (daily) ──────────────────────────────────────
    struct BotDay {
        uint256 pool;
        address[] players;
        mapping(address => uint256) scores;
        mapping(address => bool) entered;
        bool resolved;
    }
    mapping(uint256 => BotDay) private botDays;

    event BlitzEntered(uint256 hour, address player, address token);
    event BlitzScoreSubmitted(uint256 hour, address player, uint256 score);
    event BlitzResolved(uint256 hour, address[3] winners, uint256[3] payouts);
    event MatchCreated(bytes32 matchId, address player1, address token);
    event MatchJoined(bytes32 matchId, address player2);
    event MatchResolved(bytes32 matchId, address winner, uint256 payout);
    event BotBattleEntered(uint256 day, address player, address token);
    event BotBattleResolved(uint256 day, address[3] winners);

    modifier onlyOwner() { require(msg.sender == owner, "Not owner"); _; }
    modifier validToken(address t) {
        require(t == USDm || t == USDT || t == USDC, "Invalid token");
        _;
    }

    constructor(address _devWallet) {
        owner = msg.sender;
        devWallet = _devWallet;
    }

    // ── Blitz ────────────────────────────────────────────────────────────────

    function currentHour() public view returns (uint256) { return block.timestamp / 3600; }
    function currentDay()  public view returns (uint256) { return block.timestamp / 86400; }

    function enterBlitz(address token) external validToken(token) {
        uint256 h = currentHour();
        BlitzHour storage b = blitzHours[h];
        require(!b.entered[msg.sender], "Already in this hour");
        IERC20(token).transferFrom(msg.sender, address(this), ENTRY_FEE);
        b.players.push(msg.sender);
        b.entered[msg.sender] = true;
        b.pool += ENTRY_FEE;
        emit BlitzEntered(h, msg.sender, token);
    }

    function submitBlitzScore(uint256 score) external {
        uint256 h = currentHour();
        BlitzHour storage b = blitzHours[h];
        require(b.entered[msg.sender], "Not entered");
        if (score > b.scores[msg.sender]) {
            b.scores[msg.sender] = score;
            emit BlitzScoreSubmitted(h, msg.sender, score);
        }
    }

    function resolveBlitz(uint256 hour) external onlyOwner {
        BlitzHour storage b = blitzHours[hour];
        require(!b.resolved, "Already resolved");
        require(hour < currentHour(), "Hour not over");
        b.resolved = true;

        uint256 n = b.players.length;
        if (n == 0) return;

        address[3] memory top; uint256[3] memory topS;
        for (uint256 i = 0; i < n; i++) {
            address p = b.players[i]; uint256 s = b.scores[p];
            if (s > topS[0]) { topS[2]=topS[1];top[2]=top[1];topS[1]=topS[0];top[1]=top[0];topS[0]=s;top[0]=p; }
            else if (s > topS[1]) { topS[2]=topS[1];top[2]=top[1];topS[1]=s;top[1]=p; }
            else if (s > topS[2]) { topS[2]=s;top[2]=p; }
        }

        uint256 prize = (b.pool * (100 - BLITZ_RAKE)) / 100;
        uint256 totalS = topS[0] + topS[1] + topS[2];
        uint256[3] memory payouts;
        if (totalS > 0) {
            for (uint8 i = 0; i < 3; i++) {
                if (top[i] != address(0)) payouts[i] = (prize * topS[i]) / totalS;
            }
        }
        // Transfer (using first entrant's token as settlement for MVP)
        address tkn = USDm; // MVP: single token per hour enforced at frontend
        for (uint8 i = 0; i < 3; i++) {
            if (top[i] != address(0) && payouts[i] > 0) IERC20(tkn).transfer(top[i], payouts[i]);
        }
        IERC20(tkn).transfer(devWallet, (b.pool * BLITZ_RAKE) / 100);
        emit BlitzResolved(hour, top, payouts);
    }

    // ── 1v1 Match ────────────────────────────────────────────────────────────

    function createMatch(address token, bytes32 matchId) external validToken(token) {
        require(matches[matchId].player1 == address(0), "Match ID taken");
        IERC20(token).transferFrom(msg.sender, address(this), ENTRY_FEE);
        matches[matchId] = Match({
            player1: msg.sender,
            player2: address(0),
            token: token,
            pot: ENTRY_FEE,
            status: MatchStatus.Open,
            winner: address(0)
        });
        emit MatchCreated(matchId, msg.sender, token);
    }

    function joinMatch(bytes32 matchId) external {
        Match storage m = matches[matchId];
        require(m.status == MatchStatus.Open, "Match not open");
        require(msg.sender != m.player1, "Cannot play yourself");
        IERC20(m.token).transferFrom(msg.sender, address(this), ENTRY_FEE);
        m.player2 = msg.sender;
        m.pot += ENTRY_FEE;
        m.status = MatchStatus.Active;
        emit MatchJoined(matchId, msg.sender);
    }

    function resolveMatch(bytes32 matchId, address winner) external onlyOwner {
        Match storage m = matches[matchId];
        require(m.status == MatchStatus.Active, "Not active");
        require(winner == m.player1 || winner == m.player2, "Invalid winner");
        m.status = MatchStatus.Resolved;
        m.winner = winner;
        uint256 payout = (m.pot * (100 - MATCH_RAKE)) / 100;
        IERC20(m.token).transfer(winner, payout);
        IERC20(m.token).transfer(devWallet, (m.pot * MATCH_RAKE) / 100);
        emit MatchResolved(matchId, winner, payout);
    }

    function cancelMatch(bytes32 matchId) external onlyOwner {
        Match storage m = matches[matchId];
        require(m.status == MatchStatus.Open, "Can only cancel open matches");
        m.status = MatchStatus.Cancelled;
        IERC20(m.token).transfer(m.player1, ENTRY_FEE);
    }

    // ── Bot Battle ───────────────────────────────────────────────────────────

    function enterBotBattle(address token) external validToken(token) {
        uint256 day = currentDay();
        BotDay storage b = botDays[day];
        require(!b.entered[msg.sender], "Already entered today");
        IERC20(token).transferFrom(msg.sender, address(this), ENTRY_FEE);
        b.players.push(msg.sender);
        b.entered[msg.sender] = true;
        b.pool += ENTRY_FEE;
        emit BotBattleEntered(day, msg.sender, token);
    }

    function submitBotScore(uint256 score) external {
        uint256 day = currentDay();
        BotDay storage b = botDays[day];
        require(b.entered[msg.sender], "Not entered");
        if (score > b.scores[msg.sender]) b.scores[msg.sender] = score;
    }

    function resolveBotDay(uint256 day) external onlyOwner {
        BotDay storage b = botDays[day];
        require(!b.resolved && day < currentDay(), "Cannot resolve");
        b.resolved = true;
        uint256 n = b.players.length;
        if (n == 0) return;
        address[3] memory top; uint256[3] memory topS;
        for (uint256 i = 0; i < n; i++) {
            address p = b.players[i]; uint256 s = b.scores[p];
            if (s > topS[0]) { topS[2]=topS[1];top[2]=top[1];topS[1]=topS[0];top[1]=top[0];topS[0]=s;top[0]=p; }
            else if (s > topS[1]) { topS[2]=topS[1];top[2]=top[1];topS[1]=s;top[1]=p; }
            else if (s > topS[2]) { topS[2]=s;top[2]=p; }
        }
        uint256 prize = (b.pool * 85) / 100;
        uint256 totalS = topS[0] + topS[1] + topS[2];
        if (totalS > 0) {
            for (uint8 i = 0; i < 3; i++) {
                if (top[i] != address(0)) {
                    uint256 pay = (prize * topS[i]) / totalS;
                    IERC20(USDm).transfer(top[i], pay);
                }
            }
        }
        IERC20(USDm).transfer(devWallet, (b.pool * 15) / 100);
        emit BotBattleResolved(day, top);
    }

    // ── View functions ───────────────────────────────────────────────────────

    function getBlitzPool(uint256 hour) external view returns (uint256) { return blitzHours[hour].pool; }
    function getBlitzPlayerCount(uint256 hour) external view returns (uint256) { return blitzHours[hour].players.length; }
    function getBlitzScore(uint256 hour, address p) external view returns (uint256) { return blitzHours[hour].scores[p]; }
    function getMatchInfo(bytes32 matchId) external view returns (address, address, uint256, MatchStatus, address) {
        Match storage m = matches[matchId];
        return (m.player1, m.player2, m.pot, m.status, m.winner);
    }
}
