/// The notes a new, empty library starts with. They are ordinary notes: users edit or trash them.
/// Tags in examples sit in code spans so they teach the syntax without filling the sidebar.
public enum WelcomeNotes {
    /// Newest first; the first one is pinned.
    public static let bodies: [String] = [welcome, tags, formatting]

    static let welcome = """
        # Welcome to Shuin

        #shuin/start here#

        Shuin is a quiet place for notes. Everything you write stays plain markdown, and the tags you \
        type in the text organise it, so there are no folders to keep tidy.

        ## Try a few things
        - [ ] Make a new note with the new-note button
        - [ ] Type a tag such as `#ideas` anywhere in it and watch the sidebar
        - [ ] Pick a theme in Settings
        - [ ] Tick these boxes as you go

        ## Your notes are yours
        They live on this device. Export them as markdown files from Settings whenever you like, or \
        sync them to a server you run yourself.

        These welcome notes are ordinary notes: change them, or move them to the Trash when you are done.
        """

    static let tags = """
        # Tags, nested and multi-word

        #shuin/tags

        - A tag starts with a hash: `#ideas`
        - A slash nests it, and the sidebar shows the tree: `#work/projects`
        - A tag with spaces ends with a second hash: `#reading list#`
        - A note can have as many tags as you like; notes without one are under **Untagged**

        In the sidebar you can rename a tag, give it an icon or delete it. Renaming rewrites the tag in \
        every note, and deleting it keeps the notes.
        """

    static let formatting = """
        # Formatting

        #shuin/formatting

        Markdown characters fade as you write and come back when the cursor is on them.

        - **Bold**, *italic*, ~~strike~~, ==highlight== and `code`
        - [Links](https://example.com) open with a click
        - `#` starts a title, `##` a heading and `###` a subheading

        1. Numbered lists count themselves
        2. Return continues a list, and Return on an empty item ends it

        > Quotes start with `>`

        ```
        Code blocks keep their spacing.
        ```

        That is all there is to it. Happy writing.
        """
}
