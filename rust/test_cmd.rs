
#[cfg(target_os = "windows")]
use tokio::process::Command;

#[tokio::main]
async fn main() {
    let mut cmd = Command::new("cmd");
    #[cfg(target_os = "windows")]
    cmd.creation_flags(0x08000000);
}

