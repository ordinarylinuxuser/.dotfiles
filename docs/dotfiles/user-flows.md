# dotfiles user flows

How a person moves through the dotfiles area's stories, in the shape [writing-docs.md](../workflow/writing-docs.md#flows) gives. Written in Step 1, beside [the stories](user-stories.md).

## Set up a new machine

```mermaid
flowchart TD
  runOneCommand --> canStart{Can it start?}
  canStart -- no --> nameWhatIsMissing --> runOneCommand
  canStart -- yes --> suggestPieces
  suggestPieces --> changeChoices
  changeChoices --> decideConflicts
  decideConflicts --> previewChanges
  previewChanges --> confirm{Go ahead?}
  confirm -- no --> nothingChanged
  confirm -- yes --> saveOriginals
  saveOriginals --> putPiecesInPlace
  putPiecesInPlace --> offerPrograms
  offerPrograms --> checkHealth
  checkHealth --> machineReady
  putPiecesInPlace -. stopped midway .-> runItAgain
  runItAgain --> checkHealth
```

The menu is DOT-05, the preview and conflicts DOT-06, programs and private values DOT-08, and a stopped run DOT-09. The last check is DOT-18.

## Change a setting

```mermaid
flowchart TD
  changeSetting --> staysHere[staysOnThisMachine]
  staysHere --> seeDifference
  seeDifference --> decide{What is it?}
  decide -- only for here --> keepAsLocal
  decide -- for every machine --> chooseWhatToShare
  decide -- a mistake --> goBackToShared
  chooseWhatToShare --> checkForPrivateDetails
  checkForPrivateDetails -- found --> moveValueToLocal --> chooseWhatToShare
  checkForPrivateDetails -- clean --> reviewWhatGoesPublic
  reviewWhatGoesPublic --> openPullRequest
  openPullRequest --> mergeIt
  mergeIt --> updateEveryMachine
```

A change stays local by default (D-DOT-001). The view is DOT-01, keeping it DOT-02, sharing it DOT-03, going back to the shared version DOT-09, and the private check DOT-04. This machine and the others get it through DOT-19.

## Update a machine

```mermaid
flowchart TD
  askForUpdate --> online{Network there?}
  online -- no --> stayAsItWas
  online -- yes --> showWhatWillChange
  showWhatWillChange --> clash{Does it clash with a change here?}
  clash -- yes --> chooseVersion --> goAhead{Go ahead?}
  clash -- no --> goAhead
  goAhead -- no --> nothingChanged
  goAhead -- yes --> saveCopies --> applyUpdate
  applyUpdate --> removeWhatWasTakenOut
  removeWhatWasTakenOut --> askAboutNewPieces
  askAboutNewPieces --> checkHealth
  applyUpdate -. fails partway .-> eachFileOldOrNew
  eachFileOldOrNew --> sayWhatToDo
  stayAsItWas --> sayWhatToDo
```

The update is DOT-19, a new piece DOT-07, and the check DOT-18. Add-on versions change only through DOT-20.

## Bring in an existing machine

```mermaid
flowchart TD
  lookAtMachine --> listUnsavedWork
  listUnsavedWork --> setAsideWhatIsOnlyBehind
  setAsideWhatIsOnlyBehind --> nextDifference
  nextDifference --> decide{Keep, share, or drop?}
  decide -- keep --> keepAsLocal --> more{More left?}
  decide -- share --> addToShareList --> more
  decide -- drop --> saveCopyThenDrop --> more
  more -- yes --> nextDifference
  more -- stop for now --> carryOnLater --> nextDifference
  more -- no --> protectRunningJobs
  protectRunningJobs --> setUpFromMenu
  setUpFromMenu --> checkHealth
```

This is DOT-10. It leads into the menu, DOT-05, and what is shared goes through DOT-03.

## Find something and change the setup

```mermaid
flowchart TD
  wantToDoSomething --> which{What am I after?}
  which -- a key or command --> searchShortcuts
  which -- a helper --> pickHelper
  which -- a piece --> openCatalogue
  openCatalogue --> openMenuAgain
  openMenuAgain --> turnPieceOnOrOff
  turnPieceOnOrOff --> newTerminalWorks
  newTerminalWorks -. not right .-> bringBackSavedFiles
```

Shortcuts are DOT-11, helpers DOT-15, the catalogue DOT-17, switching a piece DOT-07, and bringing files back DOT-09. DOT-12, DOT-13, DOT-14, DOT-16, and DOT-21 describe how things behave and have no path of their own.
