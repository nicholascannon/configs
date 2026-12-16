# Git identity and signing

Identity and signing live in `~/.gitconfig`, outside this public repo.

1. Create a GPG key, or import an existing one with `gpg --import <file>`:

   ```sh
   gpg --quick-generate-key "Your Name <you@example.com>" ed25519 sign 2y
   ```

2. Find the key ID, which is the part after `ed25519/`:

   ```sh
   gpg --list-secret-keys --keyid-format=long
   ```

3. Configure git. Do not use `--global`: it writes to the tracked config in this
   repo if `~/.gitconfig` does not exist.

   ```sh
   git config --file ~/.gitconfig user.name "Your Name"
   git config --file ~/.gitconfig user.email "you@example.com"
   git config --file ~/.gitconfig user.signingkey <key-id>
   git config --file ~/.gitconfig commit.gpgsign true
   ```

4. Add the public key to [GitHub](https://github.com/settings/keys). Its email
   must be verified on your account.

   ```sh
   gpg --armor --export <key-id>
   ```

5. Restart the GPG agent and check that signing works:

   ```sh
   gpgconf --kill gpg-agent
   echo test | gpg --clearsign
   ```
