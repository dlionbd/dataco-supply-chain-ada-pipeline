# Data

The dataset is **not committed** to this repository (~90 MB CSV).

## How to obtain

1. Sign in to [Kaggle](https://www.kaggle.com/) (free account).
2. Download the **DataCo Smart Supply Chain** dataset:
   <https://www.kaggle.com/datasets/shashwatwork/dataco-smart-supply-chain-for-big-data-analysis>
3. Unzip and place `DataCoSupplyChainDataset.csv` directly inside this folder
   (i.e. `data/DataCoSupplyChainDataset.csv`).

## Files used by this project

| File | Used by |
|---|---|
| `DataCoSupplyChainDataset.csv` | `python/etl.py` |

Other files in the Kaggle download (`tokenized_access_logs.csv`, description files) are not used by the pipeline.

## License of the data

The dataset is published on Kaggle by its original contributors. Check the Kaggle page for the data license - this repository's MIT license covers only the code in this repo, not the data.
