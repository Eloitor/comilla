# Language models and terms

[Install](../README.md#install) · [Instalación](../README.es.md#instalación) · [User guide](guide.md)

Comilla’s [MIT License](../LICENSE) covers its original code. The source archive excludes model weights, training data, test clips and compiled libraries. Check each supplier’s terms for your use before you download a model. This project targets research and private study.

| Item | Source and terms |
| --- | --- |
| English | [Auto-AVSR](https://github.com/mpc001/auto_avsr#license), [visual checkpoint](https://huggingface.co/nguyenvulebinh/auto_avsr_visual_trlrwlrs2lrs3vox2avsp_base) and [token list](https://github.com/mpc001/auto_avsr/blob/182b62837773ab01052d4ac21ef1d2203ea7d267/spm/unigram/unigram5000_units.txt). The authors license their code under [Apache 2.0](../Resources/Licenses/AutoAVSR.txt). Their note explains that model terms can depend on the training data. |
| Spanish | [Ma, Petridis and Pantic](https://github.com/mpc001/Visual_Speech_Recognition_for_Multiple_Languages#model-zoo). The visual model and the Spanish language model come from this project. The [license](../Resources/Licenses/Spanish.txt) sets conditions for research, private study and comparison. It restricts commercial uses of the content. |
| MLX | The local app includes [Apple MLX](https://github.com/ml-explore/mlx) and its [MIT notice](../Resources/Licenses/MLX.txt). |
| Test clips | The optional tests download [public examples](evaluation.md#evaluation-material). They have their own terms. |

Before sharing a built app or using a model commercially, check the rights for the weights, training data and converted files. A license for code alone does not grant those rights.

## Choose a language

Quit the app first. Run one of these commands from the source folder.

| Command | Result |
| --- | --- |
| `Scripts/install.sh` | Try English and Spanish. If a host is unavailable, install the available language. Keep the existing app if this would drop a language. |
| `Scripts/install.sh both` | Require both. Keep the installed app if either fails. |
| `Scripts/install.sh en` | Install English only. This replaces any installed Spanish model in the app. |
| `Scripts/install.sh es` | Install Spanish only. This replaces any installed English model in the app. |

The installer reuses files from the build folder or the installed app only if the model and vocabulary match known SHA-256 values. A bad download checksum stops the build in every mode.

## Add Spanish

If Google Drive reaches its download limit, try `Scripts/install.sh both` later. You can also use the alternate links from the authors.

1. Open the authors’ [model table](https://github.com/mpc001/Visual_Speech_Recognition_for_Multiple_Languages#model-zoo). Find **VSR for multiple languages models**.
2. Get the **Spanish** visual model with WER **44.5** (186 MB). Save the original ZIP as `es.zip`. Get the **Spanish** language model (180 MB). Save it as `es-lm.zip`. Use the corresponding link and extraction code in each row. Keep the archives intact.
3. In the source folder, run `mkdir -p .build/downloads`. Put both ZIP files there. In Finder, press **⌘⇧G** to open a hidden folder.
4. Quit Comilla. Run `Scripts/install.sh both`. Open `~/Applications/Comilla.app` and choose **Español**.

If you see **Wrong SHA-256**, check the filename and source. Replace only the named file with the exact original. The script checks the bytes before it reads the archive or loads any weights. Leave the checks enabled.

[Scripts/models.py](../Scripts/models.py) lists the URLs and hashes. The first conversion writes `.build/models`. Installation copies the selected files into the app. Comilla needs no Python installation or internet connection to run after that.
