// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {cRepute} from "../src/cRepute.sol";

contract cReputeTest is Test {
    cRepute crepute;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address charlie = makeAddr("charlie");

    function setUp() public {
        crepute = new cRepute();
    }

    function testSubmitReviewCreatesNewReview() public {
        vm.prank(alice);
        crepute.submitReview(bob, 5, "Great service!", "TestContext");

        (cRepute.Review memory review, bool exists) = crepute.getReviewFor(bob, alice);
        assertTrue(exists);
        assertEq(review.reviewer, alice);
        assertEq(review.subject, bob);
        assertEq(review.rating, 5);
        assertEq(review.comment, "Great service!");
        assertEq(review.context, "TestContext");
        assertEq(review.createdAt, review.updatedAt);

        cRepute.SubjectStats memory stats = crepute.getSubjectStats(bob);
        assertEq(stats.totalReviews, 1);
        assertEq(stats.sumRatings, 5);
        assertEq(stats.lastUpdated, review.createdAt);
    }

    function testSubmitReviewRevertsOnInvalidRating() public {
        vm.prank(alice);
        vm.expectRevert(cRepute.cRepute__InvalidRating.selector);
        crepute.submitReview(bob, 0, "Bad rating", "");

        vm.prank(alice);
        vm.expectRevert(cRepute.cRepute__InvalidRating.selector);
        crepute.submitReview(bob, 6, "Bad rating", "");
    }

    function testSubmitReviewRevertsOnZeroAddressSubject() public {
        vm.prank(alice);
        vm.expectRevert(cRepute.cRepute__ZeroAddressSubject.selector);
        crepute.submitReview(address(0), 5, "Zero address", "");
    }

    function testSubmitReviewRevertsOnEmptyComment() public {
        vm.prank(alice);
        vm.expectRevert(cRepute.cRepute__EmptyCommentNotAllowed.selector);
        crepute.submitReview(bob, 5, "", "");
    }

    function testSubmitReviewUpdatesExistingReview() public {
        vm.prank(alice);
        crepute.submitReview(bob, 5, "Great!", "");

        vm.warp(block.timestamp + 1);

        vm.prank(alice);
        crepute.submitReview(bob, 3, "Okay now", "UpdatedContext");

        (cRepute.Review memory review, bool exists) = crepute.getReviewFor(bob, alice);
        assertTrue(exists);
        assertEq(review.rating, 3);
        assertEq(review.comment, "Okay now");
        assertEq(review.context, "UpdatedContext");
        assertGt(review.updatedAt, review.createdAt);

        cRepute.SubjectStats memory stats = crepute.getSubjectStats(bob);
        assertEq(stats.totalReviews, 1);
        assertEq(stats.sumRatings, 3);
    }

    function testDeleteReview() public {
        vm.prank(alice);
        crepute.submitReview(bob, 4, "Good", "");

        vm.prank(alice);
        crepute.deleteReview(bob);

        (, bool exists) = crepute.getReviewFor(bob, alice);
        assertFalse(exists);

        cRepute.SubjectStats memory stats = crepute.getSubjectStats(bob);
        assertEq(stats.totalReviews, 0);
        assertEq(stats.sumRatings, 0);
    }

    function testDeleteReviewRevertsIfNotExists() public {
        vm.prank(alice);
        vm.expectRevert(cRepute.cRepute__ReviewDoesNotExist.selector);
        crepute.deleteReview(bob);
    }

    function testDeleteReviewRevertsIfNoReview() public {
        vm.prank(alice);
        crepute.submitReview(bob, 4, "Good", "");

        vm.prank(charlie);
        vm.expectRevert(cRepute.cRepute__ReviewDoesNotExist.selector);
        crepute.deleteReview(bob);
    }

    function testGetAverageRating() public {
        vm.prank(alice);
        crepute.submitReview(bob, 5, "Five", "");

        vm.prank(charlie);
        crepute.submitReview(bob, 3, "Three", "");

        uint256 average = crepute.getAverageRating(bob);
        assertEq(average, (8 * 1e18) / 2); // (5+3)/2 = 4, but with 18 decimals
    }

    function testGetAverageRatingNoReviews() public view {
        uint256 average = crepute.getAverageRating(bob);
        assertEq(average, 0);
    }

    function testConstants() public view {
        assertEq(crepute.MIN_RATING(), 1);
        assertEq(crepute.MAX_RATING(), 5);
    }

    function testGetNextReviewId() public {
        assertEq(crepute.getNextReviewId(), 1);

        vm.prank(alice);
        crepute.submitReview(bob, 5, "Test", "");

        assertEq(crepute.getNextReviewId(), 2);
    }
}