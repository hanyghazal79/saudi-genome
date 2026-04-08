"""
Multi‑task survival model with shared layers and two Cox output heads.
Trains and validates DFS and OS simultaneously. Includes Breslow baseline
hazard estimation for survival probabilities.
"""

import logging
import numpy as np
import pandas as pd
import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import DataLoader, TensorDataset
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import brier_score_loss
from sklearn.calibration import calibration_curve
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from lifelines import KaplanMeierFitter
from sksurv.metrics import concordance_index_censored, cumulative_dynamic_auc
from sksurv.util import Surv
from pathlib import Path
from typing import Tuple, Dict, Optional, List
import matplotlib.pyplot as plt
import json
import os

logger = logging.getLogger(__name__)

# ----------------------------------------------------------------------------
# Cox negative partial log‑likelihood
# ----------------------------------------------------------------------------

def neg_partial_log_likelihood(
    risk: torch.Tensor, event: torch.Tensor, duration: torch.Tensor
) -> torch.Tensor:
    order = torch.argsort(duration, descending=True)
    risk_sorted = risk[order]
    event_sorted = event[order]
    exp_risk = torch.exp(risk_sorted)
    cumsum = torch.cumsum(exp_risk, dim=0)
    ll = event_sorted * (risk_sorted - torch.log(cumsum + 1e-8))
    return -torch.sum(ll)


# ----------------------------------------------------------------------------
# Neural network architecture
# ----------------------------------------------------------------------------

class MultiTaskSurvivalNet(nn.Module):
    def __init__(self, input_dim: int, shared_layers: List[int] = [128, 64, 32], dropout_rate: float = 0.3):
        super().__init__()
        layers = []
        prev = input_dim
        for h in shared_layers:
            layers.append(nn.Linear(prev, h))
            layers.append(nn.ReLU())
            layers.append(nn.Dropout(dropout_rate))
            prev = h
        self.shared = nn.Sequential(*layers)
        self.dfs_head = nn.Linear(prev, 1)
        self.os_head = nn.Linear(prev, 1)

    def forward(self, x: torch.Tensor) -> Tuple[torch.Tensor, torch.Tensor]:
        shared = self.shared(x)
        dfs_risk = self.dfs_head(shared).squeeze(-1)
        os_risk = self.os_head(shared).squeeze(-1)
        return dfs_risk, os_risk


# ----------------------------------------------------------------------------
# Main model class
# ----------------------------------------------------------------------------

class MultiTaskSurvivalModel:
    def __init__(
        self,
        input_dim: int,
        shared_layers: List[int] = [128, 64, 32],
        dropout_rate: float = 0.3,
        learning_rate: float = 1e-3,
        batch_size: int = 256,
        epochs: int = 300,
        patience: int = 30,
    ):
        self.input_dim = input_dim
        self.device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
        self.net = MultiTaskSurvivalNet(input_dim, shared_layers, dropout_rate).to(self.device)
        self.optimizer = optim.Adam(self.net.parameters(), lr=learning_rate)
        self.batch_size = batch_size
        self.epochs = epochs
        self.patience = patience
        self.scaler = StandardScaler()
        self.feature_names = None
        self.baseline_times_dfs = None
        self.baseline_hazard_dfs = None
        self.baseline_times_os = None
        self.baseline_hazard_os = None
        self.model_version = "multitask-v1.0"

    # ------------------------------------------------------------------------
    # Training
    # ------------------------------------------------------------------------
    def fit(
        self,
        X: pd.DataFrame,
        dfs_duration: np.ndarray,
        dfs_event: np.ndarray,
        os_duration: np.ndarray,
        os_event: np.ndarray,
        val_split: float = 0.2,
        random_state: int = 42,
    ) -> Dict[str, List[float]]:
        # Split into training and validation sets
        X_train, X_val, d_dfs_tr, d_dfs_val, e_dfs_tr, e_dfs_val, d_os_tr, d_os_val, e_os_tr, e_os_val = train_test_split(
            X, dfs_duration, dfs_event, os_duration, os_event,
            test_size=val_split, random_state=random_state, stratify=dfs_event
        )
        # Standardize
        X_train_scaled = self.scaler.fit_transform(X_train)
        X_val_scaled = self.scaler.transform(X_val)

        # Convert to tensors
        X_tr = torch.tensor(X_train_scaled, dtype=torch.float32)
        d_dfs_tr_t = torch.tensor(d_dfs_tr, dtype=torch.float32)
        e_dfs_tr_t = torch.tensor(e_dfs_tr, dtype=torch.float32)
        d_os_tr_t = torch.tensor(d_os_tr, dtype=torch.float32)
        e_os_tr_t = torch.tensor(e_os_tr, dtype=torch.float32)

        X_val_t = torch.tensor(X_val_scaled, dtype=torch.float32)
        d_dfs_val_t = torch.tensor(d_dfs_val, dtype=torch.float32)
        e_dfs_val_t = torch.tensor(e_dfs_val, dtype=torch.float32)
        d_os_val_t = torch.tensor(d_os_val, dtype=torch.float32)
        e_os_val_t = torch.tensor(e_os_val, dtype=torch.float32)

        train_loader = DataLoader(TensorDataset(X_tr, d_dfs_tr_t, e_dfs_tr_t, d_os_tr_t, e_os_tr_t),
                                  batch_size=self.batch_size, shuffle=True)
        val_loader = DataLoader(TensorDataset(X_val_t, d_dfs_val_t, e_dfs_val_t, d_os_val_t, e_os_val_t),
                                batch_size=self.batch_size, shuffle=False)

        best_val_loss = float("inf")
        patience_counter = 0
        history = {"train_loss": [], "val_loss": []}

        for epoch in range(self.epochs):
            self.net.train()
            train_loss = 0.0
            for batch in train_loader:
                xb, dd, ed, d_osb, e_osb = [b.to(self.device) for b in batch]
                self.optimizer.zero_grad()
                dfs_risk, os_risk = self.net(xb)
                loss_dfs = neg_partial_log_likelihood(dfs_risk, ed, dd)
                loss_os = neg_partial_log_likelihood(os_risk, e_osb, d_osb)
                loss = loss_dfs + loss_os
                loss.backward()
                self.optimizer.step()
                train_loss += loss.item() * xb.size(0)
            train_loss /= len(train_loader.dataset)

            self.net.eval()
            val_loss = 0.0
            with torch.no_grad():
                for batch in val_loader:
                    xb, dd, ed, d_osb, e_osb = [b.to(self.device) for b in batch]
                    dfs_risk, os_risk = self.net(xb)
                    loss_dfs = neg_partial_log_likelihood(dfs_risk, ed, dd)
                    loss_os = neg_partial_log_likelihood(os_risk, e_osb, d_osb)
                    val_loss += (loss_dfs + loss_os).item() * xb.size(0)
            val_loss /= len(val_loader.dataset)

            history["train_loss"].append(train_loss)
            history["val_loss"].append(val_loss)
            logger.info(f"Epoch {epoch+1}: train loss {train_loss:.4f}, val loss {val_loss:.4f}")

            if val_loss < best_val_loss:
                best_val_loss = val_loss
                patience_counter = 0
                self.best_state = {k: v.cpu().clone() for k, v in self.net.state_dict().items()}
            else:
                patience_counter += 1
                if patience_counter >= self.patience:
                    logger.info(f"Early stopping at epoch {epoch+1}")
                    break

        # Restore best model
        self.net.load_state_dict(self.best_state)
        self.feature_names = X.columns.tolist()

        # Compute baseline hazards on training set
        self._compute_baseline_hazards(X_train_scaled, d_dfs_tr, e_dfs_tr, d_os_tr, e_os_tr)
        return history

    def _compute_baseline_hazards(self, X_train_scaled: np.ndarray, dfs_duration, dfs_event, os_duration, os_event):
        """Breslow estimator for cumulative baseline hazard."""
        self.net.eval()
        with torch.no_grad():
            X_t = torch.tensor(X_train_scaled, dtype=torch.float32).to(self.device)
            dfs_risk, os_risk = self.net(X_t)
        dfs_risk_np = dfs_risk.cpu().numpy()
        os_risk_np = os_risk.cpu().numpy()

        # DFS
        unique_times = np.sort(np.unique(dfs_duration[dfs_event == 1]))
        cum_haz = np.zeros_like(unique_times, dtype=float)
        for i, t in enumerate(unique_times):
            risk_set = dfs_duration >= t
            denom = np.sum(np.exp(dfs_risk_np[risk_set]))
            cum_haz[i] = 1.0 / denom if denom > 0 else 0.0
        self.baseline_hazard_dfs = np.cumsum(cum_haz)
        self.baseline_times_dfs = unique_times

        # OS
        unique_times_os = np.sort(np.unique(os_duration[os_event == 1]))
        cum_haz_os = np.zeros_like(unique_times_os, dtype=float)
        for i, t in enumerate(unique_times_os):
            risk_set = os_duration >= t
            denom = np.sum(np.exp(os_risk_np[risk_set]))
            cum_haz_os[i] = 1.0 / denom if denom > 0 else 0.0
        self.baseline_hazard_os = np.cumsum(cum_haz_os)
        self.baseline_times_os = unique_times_os

    # ------------------------------------------------------------------------
    # Prediction
    # ------------------------------------------------------------------------
    def predict_risk(self, X: pd.DataFrame) -> Tuple[np.ndarray, np.ndarray]:
        if self.feature_names is None:
            raise RuntimeError("Model not trained. Call fit() first.")
        X_scaled = self.scaler.transform(X)
        X_t = torch.tensor(X_scaled, dtype=torch.float32).to(self.device)
        self.net.eval()
        with torch.no_grad():
            dfs_risk, os_risk = self.net(X_t)
        return dfs_risk.cpu().numpy(), os_risk.cpu().numpy()

    def predict_survival(self, X: pd.DataFrame, time: float = 5.0) -> Tuple[np.ndarray, np.ndarray]:
        if self.baseline_hazard_dfs is None:
            raise RuntimeError("Baseline hazard not computed. Train first.")
        dfs_risk, os_risk = self.predict_risk(X)
        # DFS
        idx_dfs = np.searchsorted(self.baseline_times_dfs, time)
        if idx_dfs >= len(self.baseline_times_dfs):
            idx_dfs = len(self.baseline_times_dfs) - 1
        base_haz_dfs = self.baseline_hazard_dfs[idx_dfs]
        dfs_surv = np.exp(-base_haz_dfs * np.exp(dfs_risk))
        # OS
        idx_os = np.searchsorted(self.baseline_times_os, time)
        if idx_os >= len(self.baseline_times_os):
            idx_os = len(self.baseline_times_os) - 1
        base_haz_os = self.baseline_hazard_os[idx_os]
        os_surv = np.exp(-base_haz_os * np.exp(os_risk))
        return dfs_surv, os_surv

    # ------------------------------------------------------------------------
    # Saving / loading
    # ------------------------------------------------------------------------
    def save(self, path: Path):
        torch.save({
            "model_state_dict": self.net.state_dict(),
            "scaler": self.scaler,
            "feature_names": self.feature_names,
            "input_dim": self.input_dim,
            "shared_layers": [128, 64, 32],
            "dropout_rate": 0.3,
            "baseline_times_dfs": self.baseline_times_dfs,
            "baseline_hazard_dfs": self.baseline_hazard_dfs,
            "baseline_times_os": self.baseline_times_os,
            "baseline_hazard_os": self.baseline_hazard_os,
            "model_version": self.model_version,
        }, path)
        logger.info(f"Model saved to {path}")

    @classmethod
    def load(cls, path: Path, device: str = "cpu"):
        checkpoint = torch.load(path, map_location=torch.device(device), weights_only=False)        
        model = cls(
            input_dim=checkpoint["input_dim"],
            shared_layers=checkpoint["shared_layers"],
            dropout_rate=checkpoint["dropout_rate"],
        )
        model.net.load_state_dict(checkpoint["model_state_dict"])
        model.scaler = checkpoint["scaler"]
        model.feature_names = checkpoint["feature_names"]
        model.baseline_times_dfs = checkpoint["baseline_times_dfs"]
        model.baseline_hazard_dfs = checkpoint["baseline_hazard_dfs"]
        model.baseline_times_os = checkpoint["baseline_times_os"]
        model.baseline_hazard_os = checkpoint["baseline_hazard_os"]
        model.model_version = checkpoint.get("model_version", "multitask-v1.0")
        model.device = torch.device(device)
        model.net.to(model.device)
        logger.info(f"Model loaded from {path}")
        return model