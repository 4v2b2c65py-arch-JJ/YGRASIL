using System;
using System.IO;
using TMPro;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

using Zenject;

namespace VoxelGame.Core
{
    public class MainMenu : MonoBehaviour
    {
        [SerializeField] private GameObject uiMenu;
        [SerializeField] private GameObject uiLoading;

        [Inject] private readonly CanvasFader canvasFader;
        [Inject] private readonly SettingsMenu settingsMenu;

        void Start()
        {
            canvasFader.Fade(false);
            settingsMenu.OnClosed.AddListener(() => uiMenu.SetActive(true));

            settingsMenu.Open(false);
            ConfigureLauncherButtons();
        }

        private void ConfigureLauncherButtons()
        {
            Button playButton = FindMenuButton("Button Start Game");
            if (playButton == null)
            {
                playButton = FindMenuButton("Button Launch God Slayer");
            }

            if (playButton == null)
            {
                Debug.LogError("Could not find the voxel Play button in the main menu.");
                return;
            }

            Button godSlayerButton = FindMenuButton("Button Launch God Slayer");
            if (godSlayerButton == playButton)
            {
                godSlayerButton = null;
            }

            if (godSlayerButton == null)
            {
                GameObject buttonObject = Instantiate(playButton.gameObject, playButton.transform.parent, false);
                godSlayerButton = buttonObject.GetComponent<Button>();
            }

            SetMenuButton(playButton, "Button Start Game", "Start Game", 156f, LoadGame);
            SetMenuButton(godSlayerButton, "Button Launch God Slayer", "Launch God Slayer", 52f, LaunchGodSlayer);
            PositionMenuButton(FindMenuButton("Button Settings"), -52f);
            PositionMenuButton(FindMenuButton("Button Exit"), -156f);
        }

        private Button FindMenuButton(string buttonName)
        {
            if (uiMenu == null)
            {
                return null;
            }

            foreach (Button button in uiMenu.GetComponentsInChildren<Button>(true))
            {
                if (button.gameObject.name == buttonName)
                {
                    return button;
                }
            }

            return null;
        }

        private void SetMenuButton(Button button, string buttonName, string label, float yPosition, UnityEngine.Events.UnityAction action)
        {
            button.gameObject.name = buttonName;
            TMP_Text text = button.GetComponentInChildren<TMP_Text>(true);
            if (text != null)
            {
                text.text = label;
            }

            PositionMenuButton(button, yPosition);
            button.onClick.RemoveAllListeners();
            button.onClick.AddListener(action);
        }

        private void PositionMenuButton(Button button, float yPosition)
        {
            if (button == null)
            {
                return;
            }

            RectTransform rectTransform = button.GetComponent<RectTransform>();
            if (rectTransform == null)
            {
                return;
            }

            rectTransform.anchoredPosition = new Vector2(rectTransform.anchoredPosition.x, yPosition);
            rectTransform.sizeDelta = new Vector2(rectTransform.sizeDelta.x, 96f);
        }

        private void Update()
        {
            if (Keyboard.current.escapeKey.isPressed)
            {
                ExitGame();
            }
        }

        public void OpenSettings()
        {
            uiMenu.SetActive(false);
            settingsMenu.Open(true);
        }

        public void LoadGame()
        {
            uiLoading.SetActive(true);

            canvasFader.Fade(true, () =>
            {
                SceneManager.LoadSceneAsync("game");
            });
        }

        public void LaunchGodSlayer()
        {
#if UNITY_EDITOR_WIN || UNITY_STANDALONE_WIN
            string workspaceRoot = null;
            string launcherPath = null;

            DirectoryInfo directory = new DirectoryInfo(Application.dataPath);
            while (directory != null)
            {
                string candidatePath = Path.Combine(directory.FullName, "scripts", "launch-god-slayer.ps1");
                if (File.Exists(candidatePath))
                {
                    workspaceRoot = directory.FullName;
                    launcherPath = candidatePath;
                    break;
                }

                directory = directory.Parent;
            }

            if (string.IsNullOrWhiteSpace(launcherPath))
            {
                workspaceRoot = Environment.GetEnvironmentVariable("DENGRAM_ROOT");
                if (!string.IsNullOrWhiteSpace(workspaceRoot))
                {
                    launcherPath = Path.Combine(workspaceRoot, "scripts", "launch-god-slayer.ps1");
                }
            }

            if (string.IsNullOrWhiteSpace(launcherPath) || !File.Exists(launcherPath))
            {
                Debug.LogError("Could not find scripts/launch-god-slayer.ps1. Set DENGRAM_ROOT to the repository root.");
                return;
            }

            string arguments = "-NoProfile -ExecutionPolicy Bypass -File \"" + launcherPath + "\"";
            System.Diagnostics.ProcessStartInfo startInfo = new System.Diagnostics.ProcessStartInfo
            {
                FileName = "powershell.exe",
                Arguments = arguments,
                UseShellExecute = false,
                CreateNoWindow = false,
                WorkingDirectory = workspaceRoot
            };

            try
            {
                System.Diagnostics.Process.Start(startInfo);
            }
            catch (Exception exception)
            {
                Debug.LogError($"Could not start the Unreal Editor launcher: {exception.Message}");
            }
#else
            Debug.LogError("The God Slayer Unreal launcher is currently supported only on Windows.");
#endif
        }

        public void ExitGame()
        {
            uiLoading.SetActive(true);

#if UNITY_EDITOR
            UnityEditor.EditorApplication.ExitPlaymode();
#else
            Application.Quit();
#endif
        }
    }
}
