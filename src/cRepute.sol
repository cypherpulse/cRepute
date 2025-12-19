// SPDX-License-Identifier: MIT

// Layout of the contract file:
// version
// imports
// errors
// interfaces, libraries, contract

// Inside Contract:
// Type declarations
// State variables
// Events
// Modifiers
// Functions

// Layout of Functions:
// constructor
// receive function (if exists)
// fallback function (if exists)
// external
// public
// internal
// private
// view & pure functions

pragma solidity ^0.8.20;

/**
 * @title cRepute - On-chain Reputation & Reviews on Celo
 * @author Senior Solidity Engineer (Cyfrin Style)
 * @notice A decentralized reputation system where any address can leave ratings and reviews for other addresses.
 *         Designed as a trust layer for dApps on the Celo network.
 * @dev This contract allows one review per reviewer-subject pair, with updates allowed.
 *      All data is publicly readable for easy integration.
 */
contract cRepute {
    // Type declarations
    struct Review {
        address reviewer;
        address subject;
        uint8 rating; // 1-5
        string comment;
        string context; // e.g., "LedgerLounge", bookingId, orderId, etc.
        uint256 createdAt;
        uint256 updatedAt;
    }

    struct SubjectStats {
        uint256 totalReviews;
        uint256 sumRatings;
        uint256 lastUpdated;
    }

    // State variables
    uint8 public constant MIN_RATING = 1;
    uint8 public constant MAX_RATING = 5;
    uint256 private s_nextReviewId = 1;
    mapping(uint256 => Review) private s_reviews;
    mapping(address => SubjectStats) private s_subjectStats;
    mapping(address subject => mapping(address reviewer => uint256 reviewId)) private s_subjectReviewerToReviewId;

    // Events
    event ReviewCreated(
        uint256 indexed reviewId,
        address indexed subject,
        address indexed reviewer,
        uint8 rating
    );

    event ReviewUpdated(
        uint256 indexed reviewId,
        address indexed subject,
        address indexed reviewer,
        uint8 rating
    );

    event ReviewDeleted(
        uint256 indexed reviewId,
        address indexed subject,
        address indexed reviewer
    );

    // Errors
    error cRepute__InvalidRating();
    error cRepute__ZeroAddressSubject();
    error cRepute__ReviewDoesNotExist();
    error cRepute__EmptyCommentNotAllowed();

    // Functions

    // constructor
    constructor() {
        // Initialize nextReviewId to 1
    }

    // external
    /**
     * @notice Submit a new review or update an existing one for a subject.
     * @dev One review per reviewer-subject pair. If updating, adjusts stats accordingly.
     * @param subject The address being reviewed.
     * @param rating The rating from 1 to 5.
     * @param comment The text review.
     * @param context Optional context (e.g., dApp name, order ID).
     */
    function submitReview(
        address subject,
        uint8 rating,
        string memory comment,
        string memory context
    ) external {
        if (subject == address(0)) {
            revert cRepute__ZeroAddressSubject();
        }
        if (rating < MIN_RATING || rating > MAX_RATING) {
            revert cRepute__InvalidRating();
        }
        if (bytes(comment).length == 0) {
            revert cRepute__EmptyCommentNotAllowed();
        }

        uint256 existingReviewId = s_subjectReviewerToReviewId[subject][msg.sender];
        if (existingReviewId == 0) {
            // New review
            uint256 reviewId = s_nextReviewId++;
            s_reviews[reviewId] = Review({
                reviewer: msg.sender,
                subject: subject,
                rating: rating,
                comment: comment,
                context: context,
                createdAt: block.timestamp,
                updatedAt: block.timestamp
            });
            s_subjectReviewerToReviewId[subject][msg.sender] = reviewId;

            SubjectStats storage stats = s_subjectStats[subject];
            stats.totalReviews++;
            stats.sumRatings += rating;
            stats.lastUpdated = block.timestamp;

            emit ReviewCreated(reviewId, subject, msg.sender, rating);
        } else {
            // Update existing review
            Review storage review = s_reviews[existingReviewId];

            SubjectStats storage stats = s_subjectStats[subject];
            stats.sumRatings = stats.sumRatings - review.rating + rating;
            stats.lastUpdated = block.timestamp;

            review.rating = rating;
            review.comment = comment;
            review.context = context;
            review.updatedAt = block.timestamp;

            emit ReviewUpdated(existingReviewId, subject, msg.sender, rating);
        }
    }

    /**
     * @notice Delete a review for a subject.
     * @dev Only the reviewer can delete their own review. Adjusts stats accordingly.
     * @param subject The address whose review is being deleted.
     */
    function deleteReview(address subject) external {
        uint256 reviewId = s_subjectReviewerToReviewId[subject][msg.sender];
        if (reviewId == 0) {
            revert cRepute__ReviewDoesNotExist();
        }

        Review storage review = s_reviews[reviewId];
        SubjectStats storage stats = s_subjectStats[subject];
        stats.totalReviews--;
        stats.sumRatings -= review.rating;
        stats.lastUpdated = block.timestamp;

        // Mark as deleted by setting rating to 0, but keep record
        review.rating = 0;
        review.updatedAt = block.timestamp;

        // Remove from mapping
        delete s_subjectReviewerToReviewId[subject][msg.sender];

        emit ReviewDeleted(reviewId, subject, msg.sender);
    }

    // view & pure functions
    /**
     * @notice Get a review by its ID.
     * @param reviewId The ID of the review.
     * @return The Review struct.
     */
    function getReview(uint256 reviewId) external view returns (Review memory) {
        return s_reviews[reviewId];
    }

    /**
     * @notice Get the review for a specific subject-reviewer pair.
     * @param subject The subject address.
     * @param reviewer The reviewer address.
     * @return The Review struct and a boolean indicating if it exists.
     */
    function getReviewFor(address subject, address reviewer) external view returns (Review memory, bool) {
        uint256 reviewId = s_subjectReviewerToReviewId[subject][reviewer];
        if (reviewId == 0) {
            return (Review({
                reviewer: address(0),
                subject: address(0),
                rating: 0,
                comment: "",
                context: "",
                createdAt: 0,
                updatedAt: 0
            }), false);
        }
        return (s_reviews[reviewId], true);
    }

    /**
     * @notice Get the stats for a subject.
     * @param subject The subject address.
     * @return The SubjectStats struct.
     */
    function getSubjectStats(address subject) external view returns (SubjectStats memory) {
        return s_subjectStats[subject];
    }

    /**
     * @notice Get the average rating for a subject.
     * @dev Returns average with 18 decimals for precision. If no reviews, returns 0.
     * @param subject The subject address.
     * @return The average rating multiplied by 1e18.
     */
    function getAverageRating(address subject) external view returns (uint256) {
        SubjectStats memory stats = s_subjectStats[subject];
        if (stats.totalReviews == 0) {
            return 0;
        }
        return (stats.sumRatings * 1e18) / stats.totalReviews;
    }

    /**
     * @notice Get the next review ID that will be assigned.
     * @return The next review ID.
     */
    function getNextReviewId() external view returns (uint256) {
        return s_nextReviewId;
    }
}