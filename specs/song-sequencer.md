# New Song Sequencer feature

- I would like to have a new feature that lets me picks a sequence of fragments, and play them back in that order.
- There should be a new button next to the "Patch Sets" button, with a similar UI.
- The default Sequence is called "Random". When selected it plays the song as usual, using the random fragment transitions
- When clicking on the button, the "Song Sequencer" dialog comes up.
- The name of the sequence is shown, and editable, as in the "Patch Sets" dialog. The "Random" name is not editable
- There is a list of all the sequences below that
- Pressing the "+" button next to the edit box puts up the sequence editing dialog and puts the user in fragment picking mode.
  - The user can pick fragments in the fragment graph.
  - As each is picked, it is added to the list in the sequence editing dialog
  - The use presses a temporary "Done Picking" button on the editing dialg when finished picking
- The dialog can edit the sequence
  - The user can drag the fragment to move it's position
  - There will be a "Delete" button to remove a fragment, like "Patch Sets"
  - A "+" buton on each entry. When  pressed the user can pick a single fragment that gets added to the sequence after the fragment where he pressed the button.
  - Pressing a "Save" button closes the editing dialg and saves the sequence to a file
  - The "Cancel" button closes the dialog without saving changes.
- Double clicking a seqence name or pressing on a pencil icon in the list item brings up the sequence editing dialog, not in picking mode
- When a sequence is selected, the song plays the fragments in that order instead of the usual random order.
