<label class="field">
    <span class="sr-only">Message</span>
    <textarea name="body" rows="{{ $rows ?? 10 }}" required minlength="2" maxlength="10000"
              placeholder="Write your message…">{{ $value }}</textarea>
</label>
@error('body')<p class="field-error">{{ $message }}</p>@enderror
<p class="muted small forum-hint">
    Formatting: <code>**bold**</code>, <code>*italic*</code>, <code>`command`</code>,
    a line with <code>```</code> before and after for terminal output, <code>- </code> for lists.
    Links work; pictures show as links.
</p>
