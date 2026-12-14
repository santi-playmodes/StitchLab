// ---- Project notes (1 DESIGN > NOTES) ------------------------------------------------
// Free text saved with the project: what it is, how it was made, what to try.
// The example projects carry their notes in Catalan and English ("notesByLang"),
// shown in the language of the interface; once edited they become plain notes.

String projectNotes = "";
JSONObject notesByLang;          // bilingual notes (the examples), or null
boolean notesFocus = false;

String currentNotes() {
  if (notesByLang != null) return notesByLang.getString(lang, notesByLang.getString("en", ""));
  return projectNotes;
}
boolean hasNotes() { return currentNotes().trim().length() > 0; }

void notesToJSON(JSONObject j) {
  if (notesByLang != null) j.setJSONObject("notesByLang", notesByLang);
  else if (projectNotes.length() > 0) j.setString("notes", projectNotes);
}
void notesFromJSON(JSONObject j) {
  notesByLang = j.hasKey("notesByLang") ? j.getJSONObject("notesByLang") : null;
  projectNotes = j.getString("notes", "");
}

// Typing in the notes. True when the key was taken.
boolean notesKey() {
  if (!notesFocus) return false;
  if (key == ESC) { key = 0; notesDone(); return true; }
  if (notesByLang != null) { projectNotes = currentNotes(); notesByLang = null; }     // edited: plain notes from now on
  if (cmdDown && (keyCode == 'V' || key == 'v' || key == 22)) {
    try {
      Object t = java.awt.Toolkit.getDefaultToolkit().getSystemClipboard().getData(java.awt.datatransfer.DataFlavor.stringFlavor);
      if (t != null) projectNotes += t.toString();
    } catch (Exception e) { }
    return true;
  }
  if (cmdDown) return false;
  if (key == BACKSPACE) { if (projectNotes.length() > 0) projectNotes = projectNotes.substring(0, projectNotes.length() - 1); return true; }
  if (key == ENTER || key == RETURN) { projectNotes += "\n"; return true; }
  if (key != CODED && key >= ' ' && key != DELETE) { projectNotes += key; return true; }
  return key != CODED;
}
void notesDone() {
  if (!notesFocus) return;
  notesFocus = false;
  if (!selftesting) pushState();        // one undo step, and the project shows as changed
}
