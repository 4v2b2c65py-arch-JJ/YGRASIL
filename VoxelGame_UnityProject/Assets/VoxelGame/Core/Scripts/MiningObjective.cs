using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace VoxelGame.Core
{
    public class MiningObjective : MonoBehaviour
    {
        private const int TargetBlocks = 10;

        private int minedBlocks;
        private GameObject canvasObject;
        private TextMeshProUGUI objectiveText;

        private void Awake()
        {
            CreateHud();
            UpdateHud();
        }

        public void OnVoxelDestroyed(Vector3Int position, byte voxel)
        {
            if (minedBlocks >= TargetBlocks)
                return;

            minedBlocks++;
            UpdateHud();
        }

        private void OnDestroy()
        {
            if (canvasObject != null)
                Destroy(canvasObject);
        }

        private void CreateHud()
        {
            canvasObject = new GameObject("Mining Objective Canvas");
            Canvas canvas = canvasObject.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;

            CanvasScaler canvasScaler = canvasObject.AddComponent<CanvasScaler>();
            canvasScaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            canvasScaler.referenceResolution = new Vector2(1920f, 1080f);
            canvasScaler.matchWidthOrHeight = 0.5f;
            canvasObject.AddComponent<GraphicRaycaster>();

            GameObject panelObject = new GameObject("Objective Panel", typeof(RectTransform), typeof(Image));
            panelObject.transform.SetParent(canvasObject.transform, false);

            RectTransform panelTransform = panelObject.GetComponent<RectTransform>();
            panelTransform.anchorMin = new Vector2(0f, 1f);
            panelTransform.anchorMax = new Vector2(0f, 1f);
            panelTransform.pivot = new Vector2(0f, 1f);
            panelTransform.anchoredPosition = new Vector2(24f, -24f);
            panelTransform.sizeDelta = new Vector2(440f, 110f);

            Image panelImage = panelObject.GetComponent<Image>();
            panelImage.color = new Color(0.06f, 0.07f, 0.09f, 0.8f);
            panelImage.raycastTarget = false;

            GameObject textObject = new GameObject("Objective Text", typeof(RectTransform), typeof(TextMeshProUGUI));
            textObject.transform.SetParent(panelObject.transform, false);

            RectTransform textTransform = textObject.GetComponent<RectTransform>();
            textTransform.anchorMin = Vector2.zero;
            textTransform.anchorMax = Vector2.one;
            textTransform.offsetMin = new Vector2(18f, 12f);
            textTransform.offsetMax = new Vector2(-18f, -12f);

            objectiveText = textObject.GetComponent<TextMeshProUGUI>();
            if (TMP_Settings.defaultFontAsset != null)
                objectiveText.font = TMP_Settings.defaultFontAsset;
            objectiveText.fontSize = 24f;
            objectiveText.fontStyle = FontStyles.Bold;
            objectiveText.alignment = TextAlignmentOptions.TopLeft;
            objectiveText.color = Color.white;
            objectiveText.raycastTarget = false;
        }

        private void UpdateHud()
        {
            if (objectiveText == null)
                return;

            objectiveText.text = minedBlocks >= TargetBlocks
                ? $"OBJECTIVE COMPLETE\nYou mined {TargetBlocks} blocks!"
                : $"OBJECTIVE\nMine {TargetBlocks} blocks: {minedBlocks}/{TargetBlocks}";
        }
    }
}