using TMPro;
using UnityEngine;
using UnityEngine.Events;
using UnityEngine.UI;

using VoxelGame.Input;
using VoxelGame.Voxel;

namespace VoxelGame.Core
{
    [System.Serializable]
    public class CompostBatchStartedEvent : UnityEvent<string>
    {
    }

    public class CompostSystem : MonoBehaviour
    {
        private const int MatterPerBatch = 5;
        private const float CompostDuration = 8f;
        private const string ForwardTriggerPath = @"F:\DENGRAM\config\forward.jsx";

        public CompostBatchStartedEvent OnCompostBatchStarted = new CompostBatchStartedEvent();

        private Inputs inputs;
        private ChunkSystem chunkSystem;
        private Transform cameraTransform;
        private int plantMatter;
        private int fertilizer;
        private bool isComposting;
        private float compostCompleteTime;
        private string statusMessage = "Harvest leaves or grass to collect plant matter.";
        private GameObject canvasObject;
        private TextMeshProUGUI compostText;

        private void Awake()
        {
            CreateHud();
            UpdateHud();
        }

        public void Initialize(Inputs inputs, ChunkSystem chunkSystem, Transform cameraTransform)
        {
            this.inputs = inputs;
            this.chunkSystem = chunkSystem;
            this.cameraTransform = cameraTransform;

            chunkSystem.OnVoxelDestroyed.AddListener(OnVoxelDestroyed);
            inputs.PlayerInputs.Compost.OnStarted.AddListener(UseCompost);
        }

        private void Update()
        {
            if (isComposting && Time.time >= compostCompleteTime)
            {
                isComposting = false;
                fertilizer++;
                statusMessage = "Fertilizer ready. Aim at dirt and press C to use it.";
            }

            UpdateHud();
        }

        private void OnDestroy()
        {
            if (chunkSystem != null)
                chunkSystem.OnVoxelDestroyed.RemoveListener(OnVoxelDestroyed);

            if (inputs != null)
                inputs.PlayerInputs.Compost.OnStarted.RemoveListener(UseCompost);

            if (canvasObject != null)
                Destroy(canvasObject);
        }

        private void OnVoxelDestroyed(Vector3Int position, byte voxel)
        {
            if (voxel >= Voxels.voxels.Length || Voxels.voxels[voxel] == null)
                return;

            string voxelName = Voxels.voxels[voxel].name;
            if (voxelName != "GRASS" && voxelName != "DECOR_GRASS" && voxelName != "LEAVES")
                return;

            plantMatter++;
            statusMessage = "Plant matter collected. Press C to start a compost batch.";
        }

        private void UseCompost()
        {
            if (cameraTransform == null || chunkSystem == null)
            {
                statusMessage = "Compost controls are unavailable because the game camera is missing.";
                return;
            }

            if (fertilizer > 0 && VoxelRaycast.Raycast(cameraTransform.position, cameraTransform.forward, 10f, out Vector3Int position, true, 1 << 9) && chunkSystem.GetVoxel(position) == Voxels.DIRT)
            {
                chunkSystem.SetVoxel(position, Voxels.GRASS, true, true, true);
                if (chunkSystem.GetVoxel(position) == Voxels.GRASS)
                {
                    fertilizer--;
                    statusMessage = "Dirt fertilized. The soil is now grass.";
                }
                else
                {
                    statusMessage = "Soil is busy updating. Try again in a moment.";
                }

                return;
            }

            if (isComposting)
            {
                statusMessage = "The compost batch is still curing.";
                return;
            }

            if (plantMatter >= MatterPerBatch)
            {
                plantMatter -= MatterPerBatch;
                isComposting = true;
                compostCompleteTime = Time.time + CompostDuration;
                statusMessage = "Composting started.";
                OnCompostBatchStarted.Invoke(ForwardTriggerPath);
                return;
            }

            statusMessage = fertilizer > 0
                ? "Aim at a dirt block and press C to apply fertilizer."
                : $"Gather {MatterPerBatch - plantMatter} more plant matter to compost.";
        }

        private void CreateHud()
        {
            canvasObject = new GameObject("Compost Canvas");
            Canvas canvas = canvasObject.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;

            CanvasScaler canvasScaler = canvasObject.AddComponent<CanvasScaler>();
            canvasScaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            canvasScaler.referenceResolution = new Vector2(1920f, 1080f);
            canvasScaler.matchWidthOrHeight = 0.5f;
            canvasObject.AddComponent<GraphicRaycaster>();

            GameObject panelObject = new GameObject("Compost Panel", typeof(RectTransform), typeof(Image));
            panelObject.transform.SetParent(canvasObject.transform, false);

            RectTransform panelTransform = panelObject.GetComponent<RectTransform>();
            panelTransform.anchorMin = new Vector2(0f, 1f);
            panelTransform.anchorMax = new Vector2(0f, 1f);
            panelTransform.pivot = new Vector2(0f, 1f);
            panelTransform.anchoredPosition = new Vector2(24f, -150f);
            panelTransform.sizeDelta = new Vector2(520f, 150f);

            Image panelImage = panelObject.GetComponent<Image>();
            panelImage.color = new Color(0.06f, 0.07f, 0.09f, 0.8f);
            panelImage.raycastTarget = false;

            GameObject textObject = new GameObject("Compost Text", typeof(RectTransform), typeof(TextMeshProUGUI));
            textObject.transform.SetParent(panelObject.transform, false);

            RectTransform textTransform = textObject.GetComponent<RectTransform>();
            textTransform.anchorMin = Vector2.zero;
            textTransform.anchorMax = Vector2.one;
            textTransform.offsetMin = new Vector2(18f, 12f);
            textTransform.offsetMax = new Vector2(-18f, -12f);

            compostText = textObject.GetComponent<TextMeshProUGUI>();
            if (TMP_Settings.defaultFontAsset != null)
                compostText.font = TMP_Settings.defaultFontAsset;
            compostText.fontSize = 21f;
            compostText.fontStyle = FontStyles.Bold;
            compostText.alignment = TextAlignmentOptions.TopLeft;
            compostText.color = Color.white;
            compostText.raycastTarget = false;
        }

        private void UpdateHud()
        {
            if (compostText == null)
                return;

            string processingStatus = isComposting
                ? $"Curing: {Mathf.Max(0, Mathf.CeilToInt(compostCompleteTime - Time.time))}s remaining"
                : $"Fertilizer: {fertilizer}";

            compostText.text = $"COMPOST\nPlant matter: {plantMatter}/{MatterPerBatch}    {processingStatus}\n{statusMessage}\nPress C / right-stick click to compost or fertilize.";
        }
    }
}