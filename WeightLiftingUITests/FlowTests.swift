import XCTest

/// Drives the core flow end-to-end and saves screenshots to /tmp/liftui-*.png
/// so the result can be inspected outside the test runner.
final class FlowTests: XCTestCase {
    func testMainFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData"]
        app.launch()
        discardActiveWorkoutIfAny(app)

        // Start a workout.
        let start = app.staticTexts["Start Workout"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        snap("01-active-empty")

        // Add Bench Press from the picker.
        app.buttons["Add Exercise"].firstMatch.tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        snap("02-picker")
        searchField.tap()
        searchField.typeText("Bench")
        let bench = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'Bench Press'")
        ).firstMatch
        XCTAssertTrue(bench.waitForExistence(timeout: 5))
        bench.tap()

        // The card should show a prefilled set and last-session history.
        let previous = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH 'Last:'")
        ).firstMatch
        XCTAssertTrue(previous.waitForExistence(timeout: 5))
        app.buttons["Add Set"].firstMatch.tap()
        sleep(1)
        snap("03-active-with-sets")

        // Bumping the weight above the all-time best earns a live PR trophy.
        // Bump every set by one step so the heaviest one must beat the old
        // best, whichever row the query resolves first.
        let prBadge = app.images["prBadge"].firstMatch
        XCTAssertFalse(prBadge.exists)
        let plusButtons = app.buttons.matching(identifier: "lb-plus")
        plusButtons.element(boundBy: 0).tap()
        plusButtons.element(boundBy: 1).tap()
        sleep(1)
        snap("03a-post-bump")
        XCTAssertTrue(prBadge.waitForExistence(timeout: 5))
        snap("03b-pr-badge")

        // Enable 2.5 lb steps from the card menu; one tap should land on .5.
        let smallSteps = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == '2.5 lb Steps'")).firstMatch
        app.buttons["exerciseCardMenu"].firstMatch.tap()
        XCTAssertTrue(smallSteps.waitForExistence(timeout: 5))
        sleep(1)
        smallSteps.tap()
        plusButtons.element(boundBy: 0).tap()
        sleep(1)
        let weightField = app.textFields.element(boundBy: 0)
        XCTAssertTrue((weightField.value as? String)?.hasSuffix(".5") == true)
        snap("03c-small-increments")
        // Step back to a whole number and restore 5 lb steps for next runs.
        plusButtons.element(boundBy: 0).tap()
        app.buttons["exerciseCardMenu"].firstMatch.tap()
        XCTAssertTrue(smallSteps.waitForExistence(timeout: 5))
        sleep(1)
        smallSteps.tap()

        // Open the progress chart from the history row.
        previous.tap()
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        sleep(1)
        snap("04-exercise-chart")
        done.tap()

        // Finish the workout.
        app.buttons["Finish"].firstMatch.tap()
        let confirm = app.buttons["Finish Workout"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        sleep(1)
        confirm.tap()

        // Relaunch to prove the workout was really persisted as finished —
        // a fresh launch with an active workout would show "Resume Workout".
        app.terminate()
        app.launchArguments = ["-demoData"]
        app.launch()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Resume Workout"].exists)

        // Body weight tab.
        app.tabBars.buttons["Body Weight"].tap()
        sleep(1)
        snap("05-body-weight")

        // Exercise library and detail.
        app.tabBars.buttons["Exercises"].tap()
        let bench2 = app.staticTexts["Bench Press"].firstMatch
        XCTAssertTrue(bench2.waitForExistence(timeout: 5))
        snap("06-library")
        bench2.tap()
        let title = app.navigationBars["Bench Press"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        sleep(1)
        snap("07-exercise-detail")
    }

    func testDeleteExercise() throws {
        let app = XCUIApplication()
        app.launch()

        // Create a custom exercise in the library.
        app.tabBars.buttons["Exercises"].tap()
        app.buttons["New Exercise"].firstMatch.tap()
        let nameField = app.textFields["Exercise name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Zz Mistake")
        app.buttons["Add"].tap()

        // Find it via search, then swipe-to-delete with confirmation.
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("Zz Mistake")
        let row = app.staticTexts["Zz Mistake"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        snap("08-swipe-delete")
        app.buttons["Delete"].firstMatch.tap()
        let confirm = app.buttons["Delete Zz Mistake"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        snap("09-delete-confirm")
        confirm.tap()

        // The row should be gone.
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))

        // Leave search mode so the toolbar is visible again.
        let cancelSearch = app.buttons["Cancel"].firstMatch
        if cancelSearch.waitForExistence(timeout: 2) {
            cancelSearch.tap()
        } else {
            app.buttons["Close"].firstMatch.tap()
        }

        // Second path: delete from the exercise's detail screen menu.
        let newExercise = app.buttons["New Exercise"].firstMatch
        XCTAssertTrue(newExercise.waitForExistence(timeout: 5))
        newExercise.tap()
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Zz Mistake")
        app.buttons["Add"].tap()

        // Search again to bring the new row on screen.
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("Zz Mistake")
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        let menu = app.buttons["exerciseMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        menu.tap()
        app.buttons["Delete Exercise"].firstMatch.tap()
        let confirm2 = app.buttons["Delete Zz Mistake"].firstMatch
        XCTAssertTrue(confirm2.waitForExistence(timeout: 5))
        sleep(1)
        confirm2.tap()

        // Should pop back to the library with the exercise gone.
        XCTAssertTrue(app.tabBars.buttons["Exercises"].waitForExistence(timeout: 5))
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
    }

    func testRemoveSetAndResumeWorkout() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData"]
        app.launch()
        discardActiveWorkoutIfAny(app)

        // Start a workout with one exercise and two sets.
        let start = app.staticTexts["Start Workout"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        start.tap()
        app.buttons["Add Exercise"].firstMatch.tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("Bench Press")
        let bench = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'Bench Press'")
        ).firstMatch
        XCTAssertTrue(bench.waitForExistence(timeout: 5))
        bench.tap()
        let addSet = app.buttons["Add Set"].firstMatch
        XCTAssertTrue(addSet.waitForExistence(timeout: 5))
        addSet.tap()

        // Remove one set with the row's delete button.
        let deleteButtons = app.buttons.matching(identifier: "deleteSet")
        XCTAssertEqual(deleteButtons.count, 2)
        deleteButtons.firstMatch.tap()
        sleep(1)
        XCTAssertEqual(deleteButtons.count, 1)
        snap("10-set-removed")

        // Finish, then reopen from history and resume.
        app.buttons["Finish"].firstMatch.tap()
        let confirm = app.buttons["Finish Workout"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        sleep(1)
        confirm.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))

        // Reopen the workout we just finished — it's the only one with a
        // single exercise and a single set.
        let finishedRow = app.staticTexts["1 exercises · 1 sets"].firstMatch
        XCTAssertTrue(finishedRow.waitForExistence(timeout: 5))
        finishedRow.tap()
        let detailMenu = app.buttons["workoutDetailMenu"].firstMatch
        XCTAssertTrue(detailMenu.waitForExistence(timeout: 10))
        detailMenu.tap()
        let resumeItem = app.buttons["Resume Workout"].firstMatch
        XCTAssertTrue(resumeItem.waitForExistence(timeout: 5))
        resumeItem.tap()

        // The screen should switch to the live workout editor.
        XCTAssertTrue(app.buttons["Finish"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(addSet.waitForExistence(timeout: 5))
        snap("11-resumed")

        // Finish again to leave clean state.
        app.buttons["Finish"].firstMatch.tap()
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        sleep(1)
        confirm.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
    }

    func testDeloadModeAndDurationExercise() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData"]
        app.launch()
        discardActiveWorkoutIfAny(app)

        // Reset de-load mode if a previous run left it on, then turn it on.
        let toggle = app.buttons["deloadToggle"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        let banner = app.staticTexts["deloadBanner"]
        if banner.exists {
            toggle.tap()
            XCTAssertTrue(banner.waitForNonExistence(timeout: 5))
        }
        toggle.tap()
        XCTAssertTrue(banner.waitForExistence(timeout: 5))
        snap("12-deload-on")

        // Start a workout and add a custom duration-tracked exercise.
        app.staticTexts["Start Workout"].firstMatch.tap()
        app.buttons["Add Exercise"].firstMatch.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        app.buttons["New"].firstMatch.tap()
        let nameField = app.textFields["Exercise name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("Zz Hold")
        app.buttons["Duration"].firstMatch.tap()
        app.buttons["Add"].firstMatch.tap()

        // The prefilled set should show a seconds field.
        XCTAssertTrue(app.staticTexts["sec"].firstMatch.waitForExistence(timeout: 5))
        snap("13-duration-set")

        // Finish; the workout should be tagged de-load in history.
        app.buttons["Finish"].firstMatch.tap()
        let confirm = app.buttons["Finish Workout"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        sleep(1)
        confirm.tap()
        XCTAssertTrue(app.staticTexts["DE-LOAD"].firstMatch.waitForExistence(timeout: 5))
        snap("14-deload-tagged")

        // Open the tagged workout: the detail shows a de-load banner row.
        app.staticTexts["DE-LOAD"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["De-load workout"].waitForExistence(timeout: 5))
        sleep(1)
        snap("15-deload-detail")
        app.navigationBars.buttons.firstMatch.tap()

        // Turn de-load back off.
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.tap()
        XCTAssertTrue(banner.waitForNonExistence(timeout: 5))
    }

    func testDurationTimer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData"]
        app.launch()
        discardActiveWorkoutIfAny(app)

        // Start a workout with a duration exercise (created by the de-load
        // test on this store; create it if this store hasn't seen one).
        app.staticTexts["Start Workout"].firstMatch.tap()
        app.buttons["Add Exercise"].firstMatch.tap()
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("Zz Hold")
        let hold = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'Zz Hold'")
        ).firstMatch
        if hold.waitForExistence(timeout: 3) {
            hold.tap()
        } else {
            app.buttons["New"].firstMatch.tap()
            let nameField = app.textFields["Exercise name"]
            XCTAssertTrue(nameField.waitForExistence(timeout: 5))
            nameField.tap()
            nameField.typeText("Zz Hold")
            app.buttons["Duration"].firstMatch.tap()
            app.buttons["Add"].firstMatch.tap()
        }

        // Open the timer from the set row's play button.
        let play = app.buttons["startTimer"].firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()
        let startButton = app.buttons["Start"].firstMatch
        XCTAssertTrue(startButton.waitForExistence(timeout: 5))
        XCTAssertTrue(app.switches["chimeToggle"].firstMatch.exists)
        sleep(1)
        snap("16-timer-ready")

        // Starting first runs a 5s get-ready lead-in.
        startButton.tap()
        XCTAssertTrue(app.staticTexts["Get ready…"].waitForExistence(timeout: 3))
        snap("16b-lead-in")

        // First start on a fresh install triggers the notification
        // permission alert; allow it so the chime backup can schedule.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons["Allow"].firstMatch
        if allow.waitForExistence(timeout: 3) {
            allow.tap()
        }

        // Wait through the lead-in for the hold to begin, run a couple of
        // seconds, then pause and log the elapsed time to the set.
        let pauseButton = app.buttons["Pause"].firstMatch
        XCTAssertTrue(pauseButton.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Hold…"].waitForExistence(timeout: 5))
        sleep(2)
        snap("17-timer-running")
        pauseButton.tap()
        let save = app.buttons["saveElapsed"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        snap("18-timer-paused")
        save.tap()
        XCTAssertTrue(app.buttons["Add Set"].firstMatch.waitForExistence(timeout: 5))

        // Clean up: discard this workout.
        app.buttons["workoutMenu"].firstMatch.tap()
        let discard = app.buttons["Discard Workout"].firstMatch
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.tap()
        let confirmDiscard = app.buttons["Discard Workout"].firstMatch
        XCTAssertTrue(confirmDiscard.waitForExistence(timeout: 5))
        sleep(1)
        confirmDiscard.tap()
        XCTAssertTrue(app.staticTexts["Start Workout"].firstMatch.waitForExistence(timeout: 5))
    }

    func testCalendar() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData"]
        app.launch()
        discardActiveWorkoutIfAny(app)

        app.tabBars.buttons["Calendar"].tap()

        // Find a day with a workout dot, paging back a few months if the
        // current month happens to be empty.
        let dottedDays = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'calendarDay-'")
        )
        var found = dottedDays.firstMatch.waitForExistence(timeout: 5)
        var hops = 0
        while !found && hops < 4 {
            app.buttons["previousMonth"].firstMatch.tap()
            found = dottedDays.firstMatch.waitForExistence(timeout: 2)
            hops += 1
        }
        XCTAssertTrue(found)
        snap("19-calendar")

        // Weekly volume card sits below the grid.
        XCTAssertTrue(app.staticTexts["Weekly Volume"].waitForExistence(timeout: 5))
        app.swipeUp()
        sleep(1)
        snap("21-weekly-volume")
        app.swipeDown()
        sleep(1)

        // Tapping lands on the workout log directly, or on a day list
        // first when that day has multiple workouts.
        dottedDays.firstMatch.tap()
        let detailMenu = app.buttons["workoutDetailMenu"].firstMatch
        if !detailMenu.waitForExistence(timeout: 5) {
            app.cells.firstMatch.tap()
            XCTAssertTrue(detailMenu.waitForExistence(timeout: 5))
        }
        snap("20-calendar-workout")
    }

    private func discardActiveWorkoutIfAny(_ app: XCUIApplication) {
        let resume = app.staticTexts["Resume Workout"]
        if resume.waitForExistence(timeout: 3) {
            resume.tap()
            app.buttons["workoutMenu"].firstMatch.tap()
            let discard = app.buttons["Discard Workout"].firstMatch
            XCTAssertTrue(discard.waitForExistence(timeout: 5))
            discard.tap()
            let confirmDiscard = app.buttons["Discard Workout"].firstMatch
            XCTAssertTrue(confirmDiscard.waitForExistence(timeout: 5))
            sleep(1)
            confirmDiscard.tap()
        }
    }

    private func snap(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: URL(fileURLWithPath: "/tmp/liftui-\(name).png"))
    }
}
